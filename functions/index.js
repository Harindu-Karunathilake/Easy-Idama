"use strict";

/**
 * EasyIdama Cloud Functions.
 *
 *  Payments      createVerificationPayment (callable), payhereNotify (HTTPS)
 *  Notifications onChatMessageCreated, onListingCreated, onListingUpdated
 *  Clean-up      onListingDeleted
 *  Accounts      deleteMyAccount, adminSetUserRole, adminSetUserStatus, adminDeleteUser
 *  Sharing       listingPage (HTTPS, behind Firebase Hosting at /l/<listingId>)
 *
 * Configuration (see README "Backend setup"):
 *  functions/.env           FUNCTIONS_REGION, PAYHERE_MERCHANT_ID, PAYHERE_SANDBOX
 *  Secret Manager           PAYHERE_APP_SECRET  (firebase functions:secrets:set PAYHERE_APP_SECRET)
 */

const {initializeApp} = require("firebase-admin/app");
const {getFirestore, FieldValue} = require("firebase-admin/firestore");
const {getAuth} = require("firebase-admin/auth");
const {getStorage} = require("firebase-admin/storage");
const {getMessaging} = require("firebase-admin/messaging");
const {setGlobalOptions} = require("firebase-functions/v2");
const {onCall, onRequest, HttpsError} = require("firebase-functions/v2/https");
const {
  onDocumentCreated,
  onDocumentUpdated,
  onDocumentDeleted,
} = require("firebase-functions/v2/firestore");
const {defineSecret, defineString, defineBoolean} = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const payhere = require("./src/payhere");
const share = require("./src/share");

initializeApp();
const db = getFirestore();

// Must match the Firestore database location (Firestore triggers run there)
// and AppConfig.functionsRegion in the Flutter app.
const REGION = process.env.FUNCTIONS_REGION || "asia-south1";
setGlobalOptions({region: REGION, maxInstances: 10});

const PAYHERE_MERCHANT_ID = defineString("PAYHERE_MERCHANT_ID", {
  description: "PayHere merchant ID (sandbox or live).",
});
const PAYHERE_SANDBOX = defineBoolean("PAYHERE_SANDBOX", {
  default: true,
  description: "true while testing with a PayHere sandbox merchant.",
});
// The per-app "Merchant Secret" shown when the app package (lk.easyidama.app)
// is added under PayHere > Integrations. Never ship this in the app.
const PAYHERE_APP_SECRET = defineSecret("PAYHERE_APP_SECRET");

// Public site that serves share links (Firebase Hosting). Must match
// AppConfig.shareBaseUrl in the app.
const SHARE_BASE_URL = defineString("SHARE_BASE_URL", {
  default: "https://easy-idama-1234.web.app",
  description: "Base URL of the Firebase Hosting site that serves /l/<listingId> share links.",
});
const PLAY_STORE_URL = "https://play.google.com/store/apps/details?id=lk.easyidama.app";

const DEFAULT_VERIFICATION_FEE_LKR = 2500;
const ID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

function requireAuth(request) {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Please sign in first.");
  }
  return request.auth.uid;
}

async function requireAdmin(request) {
  const uid = requireAuth(request);
  const snap = await db.doc(`Users/${uid}`).get();
  const user = snap.data() || {};
  if (user.role !== "admin" || user.status === "suspended") {
    throw new HttpsError("permission-denied", "Only administrators can do this.");
  }
  return uid;
}

function requireId(value, name) {
  const id = String(value || "");
  if (!ID_PATTERN.test(id)) {
    throw new HttpsError("invalid-argument", `A valid ${name} is required.`);
  }
  return id;
}

function truncate(text, max) {
  const s = String(text || "");
  return s.length > max ? `${s.slice(0, max - 1)}…` : s;
}

async function getVerificationFee() {
  const snap = await db.doc("config/public").get();
  const fee = Number(snap.get("verificationFeeLkr"));
  return Number.isFinite(fee) && fee > 0 ? fee : DEFAULT_VERIFICATION_FEE_LKR;
}

function notifyUrl() {
  return process.env.PAYHERE_NOTIFY_URL ||
    `https://${REGION}-${process.env.GCLOUD_PROJECT}.cloudfunctions.net/payhereNotify`;
}

/**
 * Stores an in-app notification (optional) and sends a push to every device
 * the user is signed in on. Dead tokens are pruned.
 */
async function notifyUser(uid, {title, body, type, data = {}, store = true}) {
  if (!uid) return;
  const userRef = db.doc(`Users/${uid}`);
  if (store) {
    await userRef.collection("notifications").add({
      title, body, type, data, read: false, createdAt: FieldValue.serverTimestamp(),
    });
  }
  const user = (await userRef.get()).data();
  if (!user || user.notificationsEnabled === false) return;
  const tokens = Array.isArray(user.fcmTokens) ? user.fcmTokens.filter(Boolean) : [];
  if (tokens.length === 0) return;

  const payloadData = {type: String(type)};
  for (const [key, value] of Object.entries(data)) payloadData[key] = String(value);

  const response = await getMessaging().sendEachForMulticast({
    tokens,
    notification: {title, body},
    data: payloadData,
    android: {priority: "high"},
    apns: {payload: {aps: {sound: "default"}}},
  });
  const dead = [];
  response.responses.forEach((r, i) => {
    const code = r.error && r.error.code;
    if (code === "messaging/registration-token-not-registered" ||
        code === "messaging/invalid-registration-token") {
      dead.push(tokens[i]);
    }
  });
  if (dead.length) {
    await userRef.update({fcmTokens: FieldValue.arrayRemove(...dead)});
  }
}

async function notifyAdmins(message) {
  const admins = await db.collection("Users").where("role", "==", "admin").get();
  await Promise.all(admins.docs.map((doc) => notifyUser(doc.id, message)));
}

async function deleteUserData(uid) {
  const listings = await db.collection("Listings").where("userId", "==", uid).get();
  for (const doc of listings.docs) {
    // Each delete fires onListingDeleted, which removes the listing's files.
    await db.recursiveDelete(doc.ref);
  }

  await getStorage().bucket().deleteFiles({prefix: `avatars/${uid}/`}).catch((e) => {
    logger.warn("Avatar clean-up failed", {uid, error: e.message});
  });

  // Keep the other person's chat history readable but anonymise this user.
  const chats = await db.collection("chats").where("participants", "array-contains", uid).get();
  const writer = db.bulkWriter();
  for (const chat of chats.docs) {
    writer.update(chat.ref, {
      [`participantInfo.${uid}`]: {name: "Deleted user", photoUrl: null},
      [`deletedUsers.${uid}`]: true,
    });
  }
  await writer.close();

  await db.recursiveDelete(db.doc(`Users/${uid}`));

  try {
    await getAuth().deleteUser(uid);
  } catch (error) {
    if (error.code !== "auth/user-not-found") throw error;
  }
}

// ---------------------------------------------------------------------------
// payments (PayHere)
// ---------------------------------------------------------------------------

/**
 * Creates a payment record for a listing-verification fee and returns the
 * PayHere checkout object for the app's PayHere SDK. The amount comes from the
 * server, never from the app.
 */
exports.createVerificationPayment = onCall(async (request) => {
  const uid = requireAuth(request);
  if (request.auth.token.email_verified !== true) {
    throw new HttpsError("failed-precondition", "Please verify your email address first.");
  }
  const listingId = requireId(request.data && request.data.listingId, "listing");

  const listingSnap = await db.doc(`Listings/${listingId}`).get();
  if (!listingSnap.exists) {
    throw new HttpsError("not-found", "Listing not found.");
  }
  const listing = listingSnap.data();
  if (listing.userId !== uid) {
    throw new HttpsError("permission-denied", "You can only verify your own listings.");
  }
  if (["pending_review", "verified"].includes(listing.verificationStatus)) {
    throw new HttpsError("failed-precondition", "Verification has already been requested.");
  }
  const docsSnap = await db.doc(`Listings/${listingId}/private/documents`).get();
  if (!docsSnap.exists || !docsSnap.get("deedPath")) {
    throw new HttpsError("failed-precondition", "Upload the deed before requesting verification.");
  }

  const user = (await db.doc(`Users/${uid}`).get()).data() || {};
  const amount = payhere.formatAmount(await getVerificationFee());
  const orderId = `VER-${Date.now().toString(36).toUpperCase()}-${listingId.slice(0, 6)}`;

  await db.doc(`payments/${orderId}`).set({
    orderId,
    type: "listing_verification",
    userId: uid,
    listingId,
    amount: Number(amount),
    currency: "LKR",
    status: "created",
    sandbox: PAYHERE_SANDBOX.value(),
    createdAt: FieldValue.serverTimestamp(),
  });

  const [firstName, ...rest] = String(user.name || "EasyIdama User").trim().split(/\s+/);
  return {
    sandbox: PAYHERE_SANDBOX.value(),
    merchant_id: PAYHERE_MERCHANT_ID.value(),
    notify_url: notifyUrl(),
    order_id: orderId,
    items: truncate(`Listing verification: ${listing.name}`, 100),
    amount: Number(amount),
    currency: "LKR",
    first_name: firstName || "EasyIdama",
    last_name: rest.join(" ") || "User",
    email: user.email || request.auth.token.email || "",
    phone: user.phone || "",
    address: truncate(listing.location || "Sri Lanka", 100),
    city: listing.district || "Colombo",
    country: "Sri Lanka",
    custom_1: listingId,
    custom_2: uid,
  };
});

/**
 * PayHere server-to-server notification. The md5sig is checked with the
 * merchant secret, and the amount must match the payment record, before a
 * listing is moved into the admin verification queue.
 */
exports.payhereNotify = onRequest(
  {secrets: [PAYHERE_APP_SECRET], invoker: "public"},
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).send("Method Not Allowed");
      return;
    }
    const body = req.body || {};
    const check = payhere.verifyNotification(body, {
      merchantId: PAYHERE_MERCHANT_ID.value(),
      merchantSecret: PAYHERE_APP_SECRET.value(),
    });
    if (!check.ok) {
      logger.warn("Rejected PayHere notification", {reason: check.reason, orderId: body.order_id});
      res.status(400).send("Invalid notification");
      return;
    }

    const orderId = String(body.order_id);
    if (!ID_PATTERN.test(orderId)) {
      res.status(400).send("Invalid order");
      return;
    }
    const paymentRef = db.doc(`payments/${orderId}`);

    let paidListingId = null;
    await db.runTransaction(async (tx) => {
      const paymentSnap = await tx.get(paymentRef);
      if (!paymentSnap.exists) {
        logger.warn("PayHere notification for unknown order", {orderId});
        return;
      }
      const payment = paymentSnap.data();
      const listingRef = db.doc(`Listings/${payment.listingId}`);
      const listingSnap = await tx.get(listingRef);

      if (payment.status === "paid") return; // PayHere may retry; stay idempotent.

      const update = {
        status: check.status,
        paymentId: String(body.payment_id || ""),
        method: body.method || null,
        statusMessage: body.status_message || null,
        updatedAt: FieldValue.serverTimestamp(),
      };

      if (check.status === "paid") {
        const amountOk = payhere.amountsMatch(payment.amount, body.payhere_amount);
        const currencyOk = String(body.payhere_currency) === payment.currency;
        if (!amountOk || !currencyOk) {
          tx.update(paymentRef, {...update, status: "amount_mismatch"});
          logger.error("PayHere amount mismatch", {orderId, got: body.payhere_amount});
          return;
        }
        update.paidAt = FieldValue.serverTimestamp();
        if (listingSnap.exists) {
          tx.update(listingRef, {
            verificationStatus: "pending_review",
            verificationOrderId: orderId,
            verificationRequestedAt: FieldValue.serverTimestamp(),
            verificationNote: FieldValue.delete(),
          });
          paidListingId = payment.listingId;
        }
      }
      tx.update(paymentRef, update);
    });

    if (paidListingId) {
      await notifyAdmins({
        title: "Verification request",
        body: "A seller paid for verification. Review their documents.",
        type: "admin_verification",
        data: {listingId: paidListingId},
      }).catch((e) => logger.warn("Admin notify failed", {error: e.message}));
    }
    res.status(200).send("OK");
  },
);

// ---------------------------------------------------------------------------
// notifications
// ---------------------------------------------------------------------------

exports.onChatMessageCreated = onDocumentCreated("chats/{chatId}/messages/{messageId}", async (event) => {
  const message = event.data && event.data.data();
  if (!message || !message.receiverId) return;
  const chat = (await db.doc(`chats/${event.params.chatId}`).get()).data() || {};
  const info = chat.participantInfo || {};
  const senderName = (info[message.senderId] && info[message.senderId].name) || "New message";
  await notifyUser(message.receiverId, {
    title: senderName,
    body: truncate(message.text, 140),
    type: "chat",
    data: {chatId: event.params.chatId, senderId: message.senderId},
    store: false,
  });
});

exports.onListingCreated = onDocumentCreated("Listings/{listingId}", async (event) => {
  const listing = event.data && event.data.data();
  if (!listing || listing.status !== "pending") return;
  await notifyAdmins({
    title: "New listing to review",
    body: truncate(listing.name, 100),
    type: "admin_listing",
    data: {listingId: event.params.listingId},
  });
});

exports.onListingUpdated = onDocumentUpdated("Listings/{listingId}", async (event) => {
  const before = event.data.before.data() || {};
  const after = event.data.after.data() || {};
  const listingId = event.params.listingId;
  const owner = after.userId;
  const name = truncate(after.name, 60);
  const data = {listingId};
  const jobs = [];

  if (before.status !== after.status) {
    if (after.status === "approved") {
      jobs.push(notifyUser(owner, {
        title: "Your listing is live", body: `${name} is now visible to buyers.`,
        type: "listing_approved", data,
      }));
    } else if (after.status === "rejected") {
      jobs.push(notifyUser(owner, {
        title: "Your listing needs changes",
        body: truncate(after.rejectionReason || `${name} was not approved.`, 140),
        type: "listing_rejected", data,
      }));
    } else if (after.status === "pending" && before.status !== "pending") {
      jobs.push(notifyAdmins({
        title: "Edited listing to review", body: name, type: "admin_listing", data,
      }));
    }
  }

  if (before.verificationStatus !== after.verificationStatus) {
    if (after.verificationStatus === "pending_review") {
      jobs.push(notifyUser(owner, {
        title: "Payment received",
        body: `We're reviewing the documents for ${name}.`,
        type: "verification_pending", data,
      }));
    } else if (after.verificationStatus === "verified") {
      jobs.push(notifyUser(owner, {
        title: "Listing verified",
        body: `${name} now shows the verified badge.`,
        type: "verification_approved", data,
      }));
    } else if (after.verificationStatus === "rejected") {
      jobs.push(notifyUser(owner, {
        title: "Verification not approved",
        body: truncate(after.verificationNote || "Please check your documents and try again.", 140),
        type: "verification_rejected", data,
      }));
    }
  }
  await Promise.all(jobs);
});

// ---------------------------------------------------------------------------
// clean-up
// ---------------------------------------------------------------------------

exports.onListingDeleted = onDocumentDeleted("Listings/{listingId}", async (event) => {
  const listing = (event.data && event.data.data()) || {};
  const listingId = event.params.listingId;
  const owner = listing.userId;
  const bucket = getStorage().bucket();
  if (owner) {
    await Promise.all([
      bucket.deleteFiles({prefix: `listings/${owner}/${listingId}/`}),
      bucket.deleteFiles({prefix: `private/${owner}/${listingId}/`}),
    ]).catch((e) => logger.warn("Storage clean-up failed", {listingId, error: e.message}));
  }
  await db.recursiveDelete(db.collection(`Listings/${listingId}/private`));
});

// ---------------------------------------------------------------------------
// accounts
// ---------------------------------------------------------------------------

/** Required by Google Play: users must be able to delete their account in-app. */
exports.deleteMyAccount = onCall(async (request) => {
  const uid = requireAuth(request);
  await deleteUserData(uid);
  return {ok: true};
});

exports.adminSetUserRole = onCall(async (request) => {
  const adminUid = await requireAdmin(request);
  const uid = requireId(request.data && request.data.uid, "user");
  const role = String(request.data && request.data.role);
  if (!["user", "admin"].includes(role)) {
    throw new HttpsError("invalid-argument", "Role must be user or admin.");
  }
  if (uid === adminUid && role !== "admin") {
    throw new HttpsError("failed-precondition", "You can't remove your own admin role.");
  }
  await db.doc(`Users/${uid}`).update({role, updatedAt: FieldValue.serverTimestamp()});
  return {ok: true};
});

exports.adminSetUserStatus = onCall(async (request) => {
  const adminUid = await requireAdmin(request);
  const uid = requireId(request.data && request.data.uid, "user");
  const status = String(request.data && request.data.status);
  if (!["active", "suspended"].includes(status)) {
    throw new HttpsError("invalid-argument", "Status must be active or suspended.");
  }
  if (uid === adminUid) {
    throw new HttpsError("failed-precondition", "You can't suspend yourself.");
  }
  await db.doc(`Users/${uid}`).update({status, updatedAt: FieldValue.serverTimestamp()});
  // Suspending also disables sign-in and signs the user out everywhere.
  await getAuth().updateUser(uid, {disabled: status === "suspended"});
  if (status === "suspended") await getAuth().revokeRefreshTokens(uid);
  return {ok: true};
});

exports.adminDeleteUser = onCall(async (request) => {
  const adminUid = await requireAdmin(request);
  const uid = requireId(request.data && request.data.uid, "user");
  if (uid === adminUid) {
    throw new HttpsError("failed-precondition", "Use Settings > Delete account for your own account.");
  }
  await deleteUserData(uid);
  return {ok: true};
});

// ---------------------------------------------------------------------------
// share links
// ---------------------------------------------------------------------------

/**
 * GET /l/<listingId>: a page with Open Graph tags so a shared link shows a
 * card (cover photo, price, title, type, size, place, verified, features) in
 * WhatsApp, Facebook, X and other apps. Only approved or sold listings are
 * shown; anything else gets a neutral "not available" page.
 */
exports.listingPage = onRequest({invoker: "public", memory: "256MiB"}, async (req, res) => {
  if (req.method !== "GET" && req.method !== "HEAD") {
    res.status(405).send("Method Not Allowed");
    return;
  }
  const base = SHARE_BASE_URL.value().replace(/\/+$/, "");
  const id = share.listingIdFromPath(req.path);
  const notFound = () => {
    res.set("Cache-Control", "public, max-age=300, s-maxage=600");
    res.status(404).type("html").send(share.renderNotFoundPage({homeUrl: base, storeUrl: PLAY_STORE_URL}));
  };
  if (!id) return notFound();

  let snap;
  try {
    snap = await db.collection("Listings").doc(id).get();
  } catch (err) {
    logger.error("listingPage read failed", {id, err: err.message});
    res.status(500).send("Something went wrong. Please try again.");
    return;
  }
  if (!snap.exists || !share.PUBLIC_STATUSES.has(snap.get("status"))) return notFound();

  const card = share.listingCard(id, snap.data());
  const html = share.renderListingPage(card, {
    pageUrl: `${base}/l/${id}`,
    appUrl: `easyidama://app/l/${id}`,
    storeUrl: PLAY_STORE_URL,
  });
  // Cached by the Hosting CDN for an hour; edits show up within that time.
  res.set("Cache-Control", "public, max-age=600, s-maxage=3600");
  res.status(200).type("html").send(html);
});
