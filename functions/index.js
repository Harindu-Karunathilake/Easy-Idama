"use strict";

/**
 * EasyIdama Cloud Functions.
 *
 *  Payments      createVerificationPayment, createBoostPayment (callable),
 *                payhereNotify (HTTPS), expireBoosts (hourly)
 *  Notifications onChatMessageCreated, onListingCreated, onListingUpdated
 *                (incl. saved-search and price-drop alerts), onReportCreated
 *  Profiles      onUserWritten (public seller profile), onReviewWritten (ratings)
 *  Stats         onFavoriteWritten (saves); views come from the app, enquiries
 *                from onChatMessageCreated
 *  Clean-up      onListingDeleted
 *  Accounts      deleteMyAccount, adminSetUserRole, adminSetUserStatus, adminDeleteUser
 *  Sharing       listingPage (HTTPS, behind Firebase Hosting at /l/<listingId>)
 *
 * Configuration (see README "Backend setup"):
 *  functions/.env           FUNCTIONS_REGION, PAYHERE_MERCHANT_ID, PAYHERE_SANDBOX
 *  Secret Manager           PAYHERE_APP_SECRET  (firebase functions:secrets:set PAYHERE_APP_SECRET)
 */

const {initializeApp} = require("firebase-admin/app");
const {getFirestore, FieldValue, Timestamp} = require("firebase-admin/firestore");
const {getAuth} = require("firebase-admin/auth");
const {getStorage} = require("firebase-admin/storage");
const {getMessaging} = require("firebase-admin/messaging");
const {setGlobalOptions} = require("firebase-functions/v2");
const {onCall, onRequest, HttpsError} = require("firebase-functions/v2/https");
const {
  onDocumentCreated,
  onDocumentUpdated,
  onDocumentDeleted,
  onDocumentWritten,
} = require("firebase-functions/v2/firestore");
const {onSchedule} = require("firebase-functions/v2/scheduler");
const {defineSecret, defineString, defineBoolean} = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const payhere = require("./src/payhere");
const share = require("./src/share");
const growth = require("./src/growth");
const i18n = require("./src/i18n");
const market = require("./src/market");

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

/** Email-verified accounts and phone-number accounts may post and pay. */
function isTrustedAccount(token) {
  return Boolean(token && (token.email_verified === true || token.phone_number));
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
async function notifyUser(uid, {title, body, key, params, type, data = {}, store = true}) {
  if (!uid) return;
  const userRef = db.doc(`Users/${uid}`);
  const user = (await userRef.get()).data();
  // Translated messages use the language the user picked in the app.
  if (key) ({title, body} = i18n.message(key, user && user.language, params));
  if (store) {
    await userRef.collection("notifications").add({
      title, body, type, data, read: false, createdAt: FieldValue.serverTimestamp(),
    });
  }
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

  // Reviews this user wrote on other sellers (their own profile is removed by
  // onUserWritten when the Users document goes).
  const written = await db.collectionGroup("reviews").where("reviewerId", "==", uid).get();
  const reviewWriter = db.bulkWriter();
  for (const doc of written.docs) reviewWriter.delete(doc.ref);
  await reviewWriter.close();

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
  if (!isTrustedAccount(request.auth.token)) {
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

async function getBoostPlans() {
  const snap = await db.doc("config/public").get();
  return growth.boostPlans(snap.get("boostPlans"));
}

/**
 * Starts a payment to feature ("boost") a live listing on the home screen and
 * at the top of search for 7 or 30 days. Prices come from config/public.
 */
exports.createBoostPayment = onCall(async (request) => {
  const uid = requireAuth(request);
  if (!isTrustedAccount(request.auth.token)) {
    throw new HttpsError("failed-precondition", "Please verify your email address first.");
  }
  const listingId = requireId(request.data && request.data.listingId, "listing");
  const days = Number(request.data && request.data.days);
  const plan = (await getBoostPlans()).find((p) => p.days === days);
  if (!plan) {
    throw new HttpsError("invalid-argument", "Choose one of the boost options.");
  }

  const listingSnap = await db.doc(`Listings/${listingId}`).get();
  if (!listingSnap.exists) throw new HttpsError("not-found", "Listing not found.");
  const listing = listingSnap.data();
  if (listing.userId !== uid) {
    throw new HttpsError("permission-denied", "You can only boost your own listings.");
  }
  if (listing.status !== "approved") {
    throw new HttpsError("failed-precondition", "Only live listings can be boosted.");
  }

  const user = (await db.doc(`Users/${uid}`).get()).data() || {};
  const amount = payhere.formatAmount(plan.priceLkr);
  const orderId = `BST-${Date.now().toString(36).toUpperCase()}-${listingId.slice(0, 6)}`;
  await db.doc(`payments/${orderId}`).set({
    orderId,
    type: "listing_boost",
    userId: uid,
    listingId,
    days: plan.days,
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
    items: truncate(`Boost for ${plan.days} days: ${listing.name}`, 100),
    amount: Number(amount),
    currency: "LKR",
    first_name: firstName || "EasyIdama",
    last_name: rest.join(" ") || "User",
    email: user.email || request.auth.token.email || "",
    phone: user.phone || request.auth.token.phone_number || "",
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
    let boosted = null;
    let credited = null;
    let deedCheck = null;
    await db.runTransaction(async (tx) => {
      const paymentSnap = await tx.get(paymentRef);
      if (!paymentSnap.exists) {
        logger.warn("PayHere notification for unknown order", {orderId});
        return;
      }
      const payment = paymentSnap.data();
      const listingRef = db.doc(`Listings/${payment.listingId || "_none"}`);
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
        if (payment.type === "boost_credits") {
          tx.set(db.doc(`Users/${payment.userId}`), {boostCredits: FieldValue.increment(Number(payment.credits) || 0)},
            {merge: true});
          credited = {owner: payment.userId, credits: Number(payment.credits) || 0};
        } else if (payment.type === "deed_check") {
          tx.set(db.doc(`deedChecks/${orderId}`), {
            userId: payment.userId,
            listingId: payment.listingId,
            listingName: listingSnap.exists ? listingSnap.get("name") : "",
            note: payment.note || "",
            amount: payment.amount,
            status: "paid",
            createdAt: FieldValue.serverTimestamp(),
            updatedAt: FieldValue.serverTimestamp(),
          });
          deedCheck = {owner: payment.userId, name: listingSnap.exists ? listingSnap.get("name") : "", id: orderId};
        } else if (listingSnap.exists && payment.type === "listing_boost") {
          const current = listingSnap.get("boostedUntil");
          const end = growth.boostEnd(current ? current.toDate() : null, new Date(), Number(payment.days) || 7);
          tx.update(listingRef, {featured: true, boostedUntil: Timestamp.fromDate(end)});
          boosted = {owner: payment.userId, listingId: payment.listingId, end, name: listingSnap.get("name")};
        } else if (listingSnap.exists) {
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

    if (boosted) {
      await notifyUser(boosted.owner, {
        key: "listing_boosted",
        params: {name: truncate(boosted.name, 60), date: boosted.end.toISOString().slice(0, 10)},
        type: "listing_boosted",
        data: {listingId: boosted.listingId},
      }).catch((e) => logger.warn("Boost notify failed", {error: e.message}));
    }
    if (credited) {
      await notifyUser(credited.owner, {
        key: "credits_added", params: {credits: credited.credits}, type: "credits_added", data: {},
      }).catch((e) => logger.warn("Credits notify failed", {error: e.message}));
    }
    if (deedCheck) {
      await Promise.all([
        notifyUser(deedCheck.owner, {
          key: "deed_check_paid", params: {name: truncate(deedCheck.name, 60)},
          type: "deed_check", data: {deedCheckId: deedCheck.id},
        }),
        notifyAdmins({
          title: "Document check booked", body: truncate(deedCheck.name, 100),
          type: "admin_deed_check", data: {deedCheckId: deedCheck.id},
        }),
      ]).catch((e) => logger.warn("Deed check notify failed", {error: e.message}));
    }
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

/** Takes the featured flag off boosts that have run out. */
exports.expireBoosts = onSchedule({schedule: "every 60 minutes", timeZone: "Asia/Colombo"}, async () => {
  const expired = await db.collection("Listings")
    .where("boostedUntil", "<=", Timestamp.now())
    .limit(500)
    .get();
  const writer = db.bulkWriter();
  for (const doc of expired.docs) {
    writer.update(doc.ref, {featured: false, boostedUntil: FieldValue.delete()});
  }
  await writer.close();
  if (expired.size) logger.info("Expired boosts", {count: expired.size});
});

// ---------------------------------------------------------------------------
// notifications
// ---------------------------------------------------------------------------

exports.onChatMessageCreated = onDocumentCreated("chats/{chatId}/messages/{messageId}", async (event) => {
  const message = event.data && event.data.data();
  if (!message || !message.receiverId) return;
  const chat = (await db.doc(`chats/${event.params.chatId}`).get()).data() || {};
  const info = chat.participantInfo || {};
  const senderName = (info[message.senderId] && info[message.senderId].name) || "New message";
  await Promise.all([
    notifyUser(message.receiverId, {
      title: senderName,
      body: truncate(message.text, 140),
      type: "chat",
      data: {chatId: event.params.chatId, senderId: message.senderId},
      store: false,
    }),
    recordReplyTime(event.params.chatId, event.params.messageId, message)
      .catch((e) => logger.warn("Reply time failed", {error: e.message})),
    recordEnquiry(message).catch((e) => logger.warn("Enquiry count failed", {error: e.message})),
  ]);
});

/** Keeps a running average of how quickly each user replies (seller profiles). */
async function recordReplyTime(chatId, messageId, message) {
  const recent = await db.collection(`chats/${chatId}/messages`)
    .orderBy("timestamp", "desc")
    .limit(3)
    .get();
  const toMsg = (doc) => {
    const ts = doc.get("timestamp");
    return {senderId: doc.get("senderId"), sentAt: ts ? ts.toDate() : null};
  };
  const current = recent.docs.find((d) => d.id === messageId);
  const previous = recent.docs.find((d) => d.id !== messageId);
  const minutes = growth.replyMinutes(previous && toMsg(previous), current ? toMsg(current) : null);
  if (minutes === null) return;
  await db.doc(`PublicProfiles/${message.senderId}`).set({
    replyCount: FieldValue.increment(1),
    replyMinutesTotal: FieldValue.increment(minutes),
  }, {merge: true});
}

/** Counts each buyer once per listing they message the seller about. */
async function recordEnquiry(message) {
  const listingId = message.listingId;
  if (!listingId || !ID_PATTERN.test(String(listingId))) return;
  const listing = await db.doc(`Listings/${listingId}`).get();
  if (!listing.exists || listing.get("userId") !== message.receiverId) return;
  const statsRef = db.doc(`listingStats/${listingId}`);
  const enquirerRef = statsRef.collection("enquirers").doc(message.senderId);
  await db.runTransaction(async (tx) => {
    const seen = await tx.get(enquirerRef);
    if (seen.exists) return;
    tx.set(enquirerRef, {at: FieldValue.serverTimestamp()});
    tx.set(statsRef, {enquiries: FieldValue.increment(1)}, {merge: true});
  });
}

exports.onListingCreated = onDocumentCreated("Listings/{listingId}", async (event) => {
  const listing = event.data && event.data.data();
  if (!listing) return;
  await checkDuplicatePhotos(event.params.listingId, listing)
    .catch((e) => logger.warn("Photo check failed", {error: e.message}));
  // Bulk uploads send one notice for the whole file instead.
  if (listing.status !== "pending" || listing.bulkUpload === true) return;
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

  if (JSON.stringify(before.imageUrls || []) !== JSON.stringify(after.imageUrls || [])) {
    jobs.push(checkDuplicatePhotos(listingId, after)
      .catch((e) => logger.warn("Photo check failed", {listingId, error: e.message})));
  }

  if (before.status !== after.status) {
    if (after.status === "approved") {
      jobs.push(notifyUser(owner, {
        key: "listing_approved", params: {name},
        type: "listing_approved", data,
      }));
    } else if (after.status === "rejected") {
      jobs.push(notifyUser(owner, {
        key: "listing_rejected",
        params: {reason: truncate(after.rejectionReason || name, 140)},
        type: "listing_rejected", data,
      }));
    } else if (after.status === "pending" && before.status !== "pending") {
      jobs.push(notifyAdmins({
        title: "Edited listing to review", body: name, type: "admin_listing", data,
      }));
    }
  }

  if (growth.becameLive(before, after)) {
    jobs.push(sendSavedSearchAlerts(listingId, after)
      .catch((e) => logger.warn("Saved-search alerts failed", {listingId, error: e.message})));
  }
  const drop = growth.priceDrop(before, after);
  if (drop) {
    jobs.push(sendPriceDropAlerts(listingId, after, drop)
      .catch((e) => logger.warn("Price-drop alerts failed", {listingId, error: e.message})));
  }

  if (before.verificationStatus !== after.verificationStatus) {
    if (after.verificationStatus === "pending_review") {
      jobs.push(notifyUser(owner, {
        key: "verification_pending", params: {name},
        type: "verification_pending", data,
      }));
    } else if (after.verificationStatus === "verified") {
      jobs.push(notifyUser(owner, {
        key: "verification_approved", params: {name},
        type: "verification_approved", data,
      }));
    } else if (after.verificationStatus === "rejected") {
      jobs.push(notifyUser(owner, {
        key: "verification_rejected",
        params: {reason: truncate(after.verificationNote || name, 140)},
        type: "verification_rejected", data,
      }));
    }
  }
  await Promise.all(jobs);
});

/**
 * Tells everyone with a matching saved search (alerts on) about a listing
 * that just went live. Each listing alerts once, even if it is edited and
 * re-approved later. Scans all saved searches; move matching to a search
 * service once there are tens of thousands.
 */
async function sendSavedSearchAlerts(listingId, listing) {
  const logRef = db.doc(`alertLog/${listingId}`);
  try {
    await logRef.create({savedSearchAlertsAt: FieldValue.serverTimestamp()});
  } catch (e) {
    return; // already alerted for this listing
  }
  const searches = await db.collectionGroup("savedSearches").where("alerts", "==", true).limit(5000).get();
  const users = new Map();
  for (const doc of searches.docs) {
    const uid = doc.ref.parent.parent.id;
    if (uid === listing.userId || users.has(uid)) continue;
    if (growth.matchesSearch(doc.get("filter"), listing)) users.set(uid, doc.get("name") || "your saved search");
  }
  const price = Number(listing.price) > 0 ? ` · ${growth.formatLkr(listing.price)}` : "";
  await Promise.all([...users].map(([uid, searchName]) => notifyUser(uid, {
    key: "saved_search",
    params: {search: truncate(searchName, 40), name: truncate(listing.name, 80), price},
    type: "saved_search",
    data: {listingId},
  })));
  if (users.size) logger.info("Saved-search alerts sent", {listingId, count: users.size});
}

/** Tells everyone who saved a listing that its price went down. */
async function sendPriceDropAlerts(listingId, listing, drop) {
  const saved = await db.collectionGroup("favorites").where("listingId", "==", listingId).limit(2000).get();
  const uids = new Set(saved.docs.map((d) => d.ref.parent.parent.id));
  uids.delete(listing.userId);
  await Promise.all([...uids].map((uid) => notifyUser(uid, {
    key: "price_drop",
    params: {name: truncate(listing.name, 60), from: growth.formatLkr(drop.from), to: growth.formatLkr(drop.to)},
    type: "price_drop",
    data: {listingId},
  })));
}

exports.onReportCreated = onDocumentCreated("reports/{reportId}", async (event) => {
  const report = (event.data && event.data.data()) || {};
  await notifyAdmins({
    title: report.type === "user" ? "User reported" : "Listing reported",
    body: truncate(report.reason, 120),
    type: "admin_report",
    data: report.listingId ? {listingId: report.listingId} : {},
  });
});

// ---------------------------------------------------------------------------
// public profiles, ratings and listing stats
// ---------------------------------------------------------------------------

/**
 * Users documents are private, so the public parts (name, photo, agent
 * details, join date) are copied to PublicProfiles/{uid} for seller pages.
 */
exports.onUserWritten = onDocumentWritten("Users/{uid}", async (event) => {
  const uid = event.params.uid;
  const ref = db.doc(`PublicProfiles/${uid}`);
  const after = event.data.after.exists ? event.data.after.data() : null;
  if (!after) {
    await db.recursiveDelete(ref);
    return;
  }
  let phoneVerified = false;
  try {
    phoneVerified = Boolean((await getAuth().getUser(uid)).phoneNumber);
  } catch (_) {
    // Deleted or emulator-only user: no badge.
  }
  const next = growth.publicProfileFromUser({...after, phoneVerified});
  const before = event.data.before.exists ? growth.publicProfileFromUser({...event.data.before.data(), phoneVerified}) : null;
  if (before && growth.sameProfile(before, next)) {
    const current = await ref.get();
    if (current.exists && current.get("name")) return;
  }
  await ref.set({...next, updatedAt: FieldValue.serverTimestamp()}, {merge: true});
});

/** Keeps the seller's average rating up to date. */
exports.onReviewWritten = onDocumentWritten("PublicProfiles/{uid}/reviews/{reviewerId}", async (event) => {
  const uid = event.params.uid;
  const reviews = await db.collection(`PublicProfiles/${uid}/reviews`).select("rating").get();
  const summary = growth.ratingSummary(reviews.docs.map((d) => d.get("rating")));
  await db.doc(`PublicProfiles/${uid}`).set(summary, {merge: true});
});

/** Counts how many people saved each listing (shown to the seller). */
exports.onFavoriteWritten = onDocumentWritten("Users/{uid}/favorites/{listingId}", async (event) => {
  const listingId = event.params.listingId;
  if (!ID_PATTERN.test(listingId)) return;
  const added = !event.data.before.exists && event.data.after.exists;
  const removed = event.data.before.exists && !event.data.after.exists;
  if (!added && !removed) return;
  const listing = await db.doc(`Listings/${listingId}`).get();
  if (!listing.exists) return;
  await db.doc(`listingStats/${listingId}`).set({saves: FieldValue.increment(added ? 1 : -1)}, {merge: true});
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
  await db.recursiveDelete(db.doc(`listingStats/${listingId}`));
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

// ---------------------------------------------------------------------------
// duplicate photos (a common sign of a fake listing)
// ---------------------------------------------------------------------------

/**
 * Looks up the md5 of each photo in Storage (no download needed) and flags
 * the listing when the same file is used by another seller's listing.
 */
async function checkDuplicatePhotos(listingId, listing) {
  const urls = Array.isArray(listing.imageUrls) ? listing.imageUrls.slice(0, 10) : [];
  const bucket = getStorage().bucket();
  let duplicateOf = null;
  for (const url of urls) {
    const path = market.storagePathFromUrl(url);
    if (!path) continue;
    let md5;
    try {
      [{md5Hash: md5}] = await bucket.file(path).getMetadata();
    } catch (_) {
      continue;
    }
    if (!md5) continue;
    const ref = db.doc(`photoHashes/${market.hashId(md5)}`);
    const existing = await ref.get();
    if (existing.exists && existing.get("userId") !== listing.userId) {
      duplicateOf = existing.get("listingId");
    } else if (!existing.exists) {
      await ref.set({listingId, userId: listing.userId, createdAt: FieldValue.serverTimestamp()});
    }
  }
  if (duplicateOf && listing.photoWarning !== true) {
    await db.doc(`Listings/${listingId}`).update({photoWarning: true, photoDuplicateOf: duplicateOf});
    await notifyAdmins({
      title: "Possible copied photos",
      body: `${truncate(listing.name, 60)} uses a photo from another seller's listing.`,
      type: "admin_listing",
      data: {listingId},
    });
  }
}

// ---------------------------------------------------------------------------
// wanted requests
// ---------------------------------------------------------------------------

/** Tells sellers with a matching live listing that a buyer is looking. */
exports.onWantedCreated = onDocumentCreated("wanted/{wantedId}", async (event) => {
  const wanted = event.data && event.data.data();
  if (!wanted || wanted.status !== "open") return;
  const snap = await db.collection("Listings")
    .where("status", "==", "approved")
    .where("category", "==", wanted.category)
    .where("district", "==", wanted.district)
    .limit(200)
    .get();
  const owners = new Set();
  for (const doc of snap.docs) {
    const l = doc.data();
    if (l.userId && l.userId !== wanted.userId && market.wantedMatches(wanted, l)) owners.add(l.userId);
    if (owners.size >= 25) break;
  }
  const text = market.describeWanted(wanted);
  await Promise.all([...owners].map((uid) => notifyUser(uid, {
    key: "wanted_match", params: {wanted: text}, type: "wanted_match", data: {wantedId: event.params.wantedId},
  }).catch((e) => logger.warn("Wanted notify failed", {uid, error: e.message}))));
  await event.data.ref.update({notifiedSellers: owners.size});
});

// ---------------------------------------------------------------------------
// market trends
// ---------------------------------------------------------------------------

async function refreshTrends() {
  const snap = await db.collection("Listings")
    .where("category", "==", "Land")
    .where("status", "in", ["approved", "sold"])
    .select("category", "status", "purpose", "price", "landSize", "landSizeUnit", "district", "createdAt")
    .get();
  const listings = snap.docs.map((d) => {
    const l = d.data();
    return {...l, createdAt: l.createdAt && l.createdAt.toDate ? l.createdAt.toDate() : null};
  });
  const districts = market.landTrends(listings);
  await db.doc("stats/landTrends").set({districts, listings: listings.length, updatedAt: FieldValue.serverTimestamp()});
  return Object.keys(districts).length;
}

exports.refreshTrends = onSchedule({schedule: "every day 03:00", timeZone: "Asia/Colombo"}, async () => {
  await refreshTrends();
});

exports.adminRefreshTrends = onCall(async (request) => {
  await requireAdmin(request);
  return {districts: await refreshTrends()};
});

// ---------------------------------------------------------------------------
// agent plans: boost credit packs, bulk upload, agency teams
// ---------------------------------------------------------------------------

async function publicConfig() {
  return (await db.doc("config/public").get()).data() || {};
}

async function requireTrusted(request) {
  const uid = requireAuth(request);
  if (!isTrustedAccount(request.auth.token)) {
    throw new HttpsError("failed-precondition", "Please verify your email address first.");
  }
  return uid;
}

function checkout(user, token, {orderId, items, amount, address, city, custom1, uid}) {
  const [firstName, ...rest] = String(user.name || "EasyIdama User").trim().split(/\s+/);
  return {
    sandbox: PAYHERE_SANDBOX.value(),
    merchant_id: PAYHERE_MERCHANT_ID.value(),
    notify_url: notifyUrl(),
    order_id: orderId,
    items: truncate(items, 100),
    amount: Number(amount),
    currency: "LKR",
    first_name: firstName || "EasyIdama",
    last_name: rest.join(" ") || "User",
    email: user.email || token.email || "",
    phone: user.phone || token.phone_number || "",
    address: truncate(address || "Sri Lanka", 100),
    city: city || "Colombo",
    country: "Sri Lanka",
    custom_1: custom1 || "",
    custom_2: uid,
  };
}

/** Starts a payment for a pack of boost credits (one credit = 7 days). */
exports.createCreditsPayment = onCall(async (request) => {
  const uid = await requireTrusted(request);
  const credits = Number(request.data && request.data.credits);
  const pack = market.creditPacks((await publicConfig()).creditPacks).find((p) => p.credits === credits);
  if (!pack) throw new HttpsError("invalid-argument", "Choose one of the credit packs.");
  const user = (await db.doc(`Users/${uid}`).get()).data() || {};
  const amount = payhere.formatAmount(pack.priceLkr);
  const orderId = `CRD-${Date.now().toString(36).toUpperCase()}-${uid.slice(0, 6)}`;
  await db.doc(`payments/${orderId}`).set({
    orderId, type: "boost_credits", userId: uid, credits: pack.credits,
    amount: Number(amount), currency: "LKR", status: "created",
    sandbox: PAYHERE_SANDBOX.value(), createdAt: FieldValue.serverTimestamp(),
  });
  return checkout(user, request.auth.token, {
    orderId, items: `${pack.credits} boost credits`, amount, custom1: "credits", uid,
  });
});

/** Spends one credit to boost a live listing for 7 more days. */
exports.useBoostCredit = onCall(async (request) => {
  const uid = await requireTrusted(request);
  const listingId = requireId(request.data && request.data.listingId, "listing");
  const userRef = db.doc(`Users/${uid}`);
  const listingRef = db.doc(`Listings/${listingId}`);
  const end = await db.runTransaction(async (tx) => {
    const [userSnap, listingSnap] = await Promise.all([tx.get(userRef), tx.get(listingRef)]);
    if (!listingSnap.exists) throw new HttpsError("not-found", "Listing not found.");
    const listing = listingSnap.data();
    if (listing.userId !== uid) throw new HttpsError("permission-denied", "You can only boost your own listings.");
    if (listing.status !== "approved") throw new HttpsError("failed-precondition", "Only live listings can be boosted.");
    if ((Number(userSnap.get("boostCredits")) || 0) < 1) {
      throw new HttpsError("failed-precondition", "You have no boost credits left.");
    }
    const current = listing.boostedUntil;
    const until = growth.boostEnd(current ? current.toDate() : null, new Date(), market.CREDIT_DAYS);
    tx.update(userRef, {boostCredits: FieldValue.increment(-1)});
    tx.update(listingRef, {featured: true, boostedUntil: Timestamp.fromDate(until)});
    return until;
  });
  return {boostedUntil: end.toISOString()};
});

/**
 * Creates up to 50 listings from spreadsheet rows (agents only). They go to
 * review like any other listing; admins get one notice for the whole file.
 */
exports.bulkCreateListings = onCall({timeoutSeconds: 120}, async (request) => {
  const uid = await requireTrusted(request);
  const user = (await db.doc(`Users/${uid}`).get()).data() || {};
  if (user.isAgent !== true) {
    throw new HttpsError("permission-denied", "Turn on the agent profile in Edit profile to upload in bulk.");
  }
  if (user.status === "suspended") throw new HttpsError("permission-denied", "This account is suspended.");
  const rows = Array.isArray(request.data && request.data.rows) ? request.data.rows : [];
  if (!rows.length || rows.length > 50) throw new HttpsError("invalid-argument", "Upload between 1 and 50 rows.");
  const owner = {uid, name: user.name, photoUrl: user.profileImageUrl || null};
  const batch = db.batch();
  const errors = [];
  let created = 0;
  rows.forEach((row, i) => {
    try {
      const listing = market.listingFromRow(row, owner);
      batch.set(db.collection("Listings").doc(), {
        ...listing, bulkUpload: true,
        createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp(),
      });
      created++;
    } catch (e) {
      errors.push({row: i + 1, error: e.message});
    }
  });
  if (created) {
    await batch.commit();
    await notifyAdmins({
      title: "Bulk upload to review",
      body: `${truncate(user.name || "An agent", 40)} uploaded ${created} listings.`,
      type: "admin_listing",
      data: {},
    }).catch((e) => logger.warn("Admin notify failed", {error: e.message}));
  }
  return {created, errors};
});

/** An agent starts an agency team and becomes its owner. */
exports.createAgency = onCall(async (request) => {
  const uid = await requireTrusted(request);
  const name = String((request.data && request.data.name) || "").trim().slice(0, 80);
  if (name.length < 2) throw new HttpsError("invalid-argument", "Enter the agency name.");
  const userRef = db.doc(`Users/${uid}`);
  const user = (await userRef.get()).data() || {};
  if (user.agencyId) throw new HttpsError("failed-precondition", "You're already in an agency team.");
  const ref = db.collection("agencies").doc();
  await db.batch()
    .set(ref, {name, ownerId: uid, memberIds: [uid], createdAt: FieldValue.serverTimestamp()})
    .update(userRef, {agencyId: ref.id, isAgent: true, agencyName: name})
    .commit();
  return {agencyId: ref.id};
});

/** The agency owner adds an agent by the email they signed up with. */
exports.addAgencyMember = onCall(async (request) => {
  const uid = await requireTrusted(request);
  const email = String((request.data && request.data.email) || "").trim().toLowerCase();
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) throw new HttpsError("invalid-argument", "Enter a valid email.");
  const owner = (await db.doc(`Users/${uid}`).get()).data() || {};
  const agencyRef = owner.agencyId ? db.doc(`agencies/${owner.agencyId}`) : null;
  const agency = agencyRef ? (await agencyRef.get()).data() : null;
  if (!agency || agency.ownerId !== uid) throw new HttpsError("permission-denied", "Only the agency owner can add agents.");
  if ((agency.memberIds || []).length >= 50) throw new HttpsError("resource-exhausted", "A team can have up to 50 agents.");
  let member;
  try {
    member = await getAuth().getUserByEmail(email);
  } catch (_) {
    throw new HttpsError("not-found", "No Easy Idama account uses that email. Ask them to sign up first.");
  }
  const memberRef = db.doc(`Users/${member.uid}`);
  const memberDoc = (await memberRef.get()).data();
  if (!memberDoc) throw new HttpsError("not-found", "That account hasn't finished signing up.");
  if (memberDoc.agencyId && memberDoc.agencyId !== agencyRef.id) {
    throw new HttpsError("failed-precondition", "That agent is already in another agency team.");
  }
  await db.batch()
    .update(agencyRef, {memberIds: FieldValue.arrayUnion(member.uid)})
    .update(memberRef, {agencyId: agencyRef.id, isAgent: true, agencyName: agency.name})
    .commit();
  await notifyUser(member.uid, {
    key: "agency_added", params: {agency: agency.name}, type: "agency_added", data: {agencyId: agencyRef.id},
  }).catch((e) => logger.warn("Agency notify failed", {error: e.message}));
  return {uid: member.uid};
});

/** The owner removes an agent, or an agent leaves. The owner can't leave. */
exports.removeAgencyMember = onCall(async (request) => {
  const uid = await requireTrusted(request);
  const target = requireId((request.data && request.data.uid) || uid, "user");
  const me = (await db.doc(`Users/${uid}`).get()).data() || {};
  if (!me.agencyId) throw new HttpsError("failed-precondition", "You're not in an agency team.");
  const agencyRef = db.doc(`agencies/${me.agencyId}`);
  const agency = (await agencyRef.get()).data() || {};
  if (target !== uid && agency.ownerId !== uid) throw new HttpsError("permission-denied", "Only the owner can remove agents.");
  if (target === agency.ownerId) throw new HttpsError("failed-precondition", "The owner can't leave the team.");
  if (!(agency.memberIds || []).includes(target)) throw new HttpsError("not-found", "That agent isn't in your team.");
  await db.batch()
    .update(agencyRef, {memberIds: FieldValue.arrayRemove(target)})
    .update(db.doc(`Users/${target}`), {agencyId: FieldValue.delete()})
    .commit();
  return {ok: true};
});

// ---------------------------------------------------------------------------
// paid document (deed) checks by a lawyer
// ---------------------------------------------------------------------------

exports.createDeedCheckPayment = onCall(async (request) => {
  const uid = await requireTrusted(request);
  const listingId = requireId(request.data && request.data.listingId, "listing");
  const note = String((request.data && request.data.note) || "").trim().slice(0, 1000);
  const listingSnap = await db.doc(`Listings/${listingId}`).get();
  if (!listingSnap.exists || !share.PUBLIC_STATUSES.has(listingSnap.get("status"))) {
    throw new HttpsError("not-found", "Listing not found.");
  }
  const listing = listingSnap.data();
  const user = (await db.doc(`Users/${uid}`).get()).data() || {};
  const fee = market.deedCheckFee((await publicConfig()).deedCheckFeeLkr);
  const amount = payhere.formatAmount(fee);
  const orderId = `DCK-${Date.now().toString(36).toUpperCase()}-${listingId.slice(0, 6)}`;
  await db.doc(`payments/${orderId}`).set({
    orderId, type: "deed_check", userId: uid, listingId, note,
    amount: Number(amount), currency: "LKR", status: "created",
    sandbox: PAYHERE_SANDBOX.value(), createdAt: FieldValue.serverTimestamp(),
  });
  return checkout(user, request.auth.token, {
    orderId, items: `Document check: ${listing.name}`, amount,
    address: listing.location, city: listing.district, custom1: listingId, uid,
  });
});

/** Admins move a check along (assigned, in progress, completed). */
exports.onDeedCheckUpdated = onDocumentUpdated("deedChecks/{id}", async (event) => {
  const before = event.data.before.data() || {};
  const after = event.data.after.data() || {};
  if (before.status === after.status) return;
  await notifyUser(after.userId, {
    key: "deed_check_updated",
    params: {name: truncate(after.listingName, 60), status: market.deedCheckStatusLabel(after.status)},
    type: "deed_check",
    data: {deedCheckId: event.params.id},
  });
});

// ---------------------------------------------------------------------------
// public website: browse pages and sitemap
// ---------------------------------------------------------------------------

/**
 * GET /browse, /browse/<district>, /browse/<district>/<type>,
 * /browse/<type>: server-rendered lists of live listings for search engines
 * and people without the app.
 */
exports.browsePage = onRequest({invoker: "public", memory: "256MiB"}, async (req, res) => {
  if (req.method !== "GET" && req.method !== "HEAD") {
    res.status(405).send("Method Not Allowed");
    return;
  }
  const base = SHARE_BASE_URL.value().replace(/\/+$/, "");
  const filter = market.browseFilter(req.path, market.DISTRICTS);
  if (!filter) {
    res.status(404).type("html").send(share.renderNotFoundPage({homeUrl: base, storeUrl: PLAY_STORE_URL}));
    return;
  }
  let query = db.collection("Listings").where("status", "==", "approved");
  if (filter.district) query = query.where("district", "==", filter.district);
  if (filter.category) query = query.where("category", "==", filter.category);
  let snap;
  try {
    snap = await query.orderBy("createdAt", "desc").limit(60).get();
  } catch (err) {
    logger.error("browsePage read failed", {err: err.message});
    res.status(500).send("Something went wrong. Please try again.");
    return;
  }
  const cards = snap.docs.map((d) => share.listingCard(d.id, d.data()));
  const what = filter.category ? `${filter.category === "Land" ? "Land" : `${filter.category}s`}` : "Property";
  const where = filter.district ? ` in ${filter.district}` : " in Sri Lanka";
  const path = (d, c) => `/browse${d ? `/${market.slugify(d)}` : ""}${c ? `/${market.slugify(c)}` : ""}`;
  const navLinks = [
    {label: "All types", href: path(filter.district, null), on: !filter.category},
    ...market.CATEGORIES.map((c) => ({label: c, href: path(filter.district, c), on: filter.category === c})),
    {label: "All districts", href: path(null, filter.category), on: !filter.district},
    ...market.DISTRICTS.map((d) => ({label: d, href: path(d, filter.category), on: filter.district === d})),
  ];
  const html = share.renderBrowsePage({
    heading: `${what} for sale and rent${where}`,
    intro: `${cards.length} live listings${where} on Easy Idama. Verified deeds, direct chat with sellers.`,
    cards,
    navLinks,
    pageUrl: `${base}${path(filter.district, filter.category)}`,
    storeUrl: PLAY_STORE_URL,
  });
  res.set("Cache-Control", "public, max-age=600, s-maxage=3600");
  res.status(200).type("html").send(html);
});

exports.sitemap = onRequest({invoker: "public", memory: "256MiB"}, async (req, res) => {
  const base = SHARE_BASE_URL.value().replace(/\/+$/, "");
  const entries = [{path: "/browse"}];
  for (const d of market.DISTRICTS) {
    entries.push({path: `/browse/${market.slugify(d)}`});
    for (const c of market.CATEGORIES) entries.push({path: `/browse/${market.slugify(d)}/${market.slugify(c)}`});
  }
  const snap = await db.collection("Listings").where("status", "==", "approved")
    .select("updatedAt").limit(5000).get();
  for (const doc of snap.docs) {
    const updated = doc.get("updatedAt");
    entries.push({path: `/l/${doc.id}`, lastmod: updated && updated.toDate ? updated.toDate().toISOString().slice(0, 10) : null});
  }
  res.set("Cache-Control", "public, max-age=3600, s-maxage=21600");
  res.status(200).type("application/xml").send(market.sitemapXml(base, entries));
});
