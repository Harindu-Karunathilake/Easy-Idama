// Checks firestore.rules against a running Firestore emulator, over REST so it
// needs no extra packages:
//   firebase emulators:exec --only firestore "node tool/rules-check.mjs firestore.rules"
// Uses its own demo project and clears it first, so it never touches real data.
import {readFileSync} from "node:fs";
const [rulesPath] = process.argv.slice(2);
const HOST = `http://${process.env.FIRESTORE_EMULATOR_HOST || "127.0.0.1:8080"}`;
const P = "demo-rules";
const DOCS = `${HOST}/v1/projects/${P}/databases/(default)/documents`;

function token(uid, extra = {}) {
  if (!uid) return null;
  const b64 = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
  const now = Math.floor(Date.now() / 1000);
  return `${b64({alg: "none", typ: "JWT"})}.${b64({
    iss: `https://securetoken.google.com/${P}`, aud: P, auth_time: now, iat: now, exp: now + 3600,
    sub: uid, user_id: uid, firebase: {sign_in_provider: "password"}, ...extra,
  })}.`;
}
function val(v) {
  if (v === null) return {nullValue: null};
  if (typeof v === "boolean") return {booleanValue: v};
  if (Number.isInteger(v)) return {integerValue: String(v)};
  if (typeof v === "number") return {doubleValue: v};
  if (typeof v === "string") return {stringValue: v};
  if (v instanceof Date) return {timestampValue: v.toISOString()};
  if (Array.isArray(v)) return {arrayValue: {values: v.map(val)}};
  return {mapValue: {fields: fields(v)}};
}
function fields(o) { return Object.fromEntries(Object.entries(o).map(([k, v]) => [k, val(v)])); }

async function req(method, path, auth, body, mask) {
  const q = mask ? "?" + mask.map((m) => `updateMask.fieldPaths=${m}`).join("&") : "";
  const headers = {"Content-Type": "application/json"};
  if (auth) headers.Authorization = `Bearer ${auth}`;
  const r = await fetch(`${DOCS}/${path}${q}`, {method, headers, body: body ? JSON.stringify({fields: fields(body)}) : undefined});
  return r.status;
}
const admin = (path, data) => req("PATCH", path, "owner", data);
let pass = 0, fail = 0;
async function expect(name, allowed, p) {
  const status = await p;
  const ok = allowed ? status === 200 : status === 403;
  ok ? pass++ : fail++;
  console.log(`${ok ? "ok  " : "FAIL"} ${allowed ? "allow" : "deny "} ${name} (${status})`);
}

const rules = readFileSync(rulesPath, "utf8");
let r = await fetch(`${HOST}/emulator/v1/projects/${P}:securityRules`, {
  method: "PUT", headers: {"Content-Type": "application/json"},
  body: JSON.stringify({rules: {files: [{name: "firestore.rules", content: rules}]}}),
});
console.log("rules load:", r.status, r.status === 200 ? "" : await r.text());
await fetch(`${HOST}/emulator/v1/projects/${P}/databases/(default)/documents`, {method: "DELETE"});

const A = token("alice", {email: "a@x.test", email_verified: true});
const B = token("bob", {email: "b@x.test", email_verified: true});
const Bunverified = token("bob", {email: "b@x.test", email_verified: false});
const C = token("carol", {phone_number: "+94770000000", firebase: {sign_in_provider: "phone"}});

await admin("Users/alice", {name: "Alice", email: "a@x.test", role: "user", status: "active"});
await admin("Listings/L1", {userId: "alice", status: "approved", name: "Land"});
await admin("professionals/p1", {name: "Pro", active: true});
await admin("professionals/p2", {name: "Hidden", active: false});

const review = (by, extra = {}) => ({rating: 5, text: "Good", reviewerId: by, reviewerName: "X", reviewerPhotoUrl: null, createdAt: new Date(), updatedAt: new Date(), ...extra});
await expect("review without a chat", false, req("PATCH", "PublicProfiles/alice/reviews/bob", B, review("bob")));
await admin("chats/alice_bob", {participants: ["alice", "bob"]});
await expect("review after chatting", true, req("PATCH", "PublicProfiles/alice/reviews/bob", B, review("bob")));
await expect("review rating 6", false, req("PATCH", "PublicProfiles/alice/reviews/bob", B, review("bob", {rating: 6})));
await expect("review as someone else", false, req("PATCH", "PublicProfiles/alice/reviews/bob", A, review("bob")));
await expect("review yourself", false, req("PATCH", "PublicProfiles/alice/reviews/alice", A, review("alice")));
await expect("review with unconfirmed email", false, req("PATCH", "PublicProfiles/alice/reviews/bob", Bunverified, review("bob")));
await expect("review extra field", false, req("PATCH", "PublicProfiles/alice/reviews/bob", B, review("bob", {verified: true})));
await admin("chats/alice_carol", {participants: ["alice", "carol"]});
await expect("review by phone account", true, req("PATCH", "PublicProfiles/alice/reviews/carol", C, review("carol")));
await expect("read reviews signed out", true, req("GET", "PublicProfiles/alice/reviews/bob", null));
await expect("delete own review", true, req("DELETE", "PublicProfiles/alice/reviews/carol", C));

await expect("write own public profile", false, req("PATCH", "PublicProfiles/alice", A, {name: "Fake", ratingAverage: 5}));
await admin("PublicProfiles/alice", {name: "Alice"});
await expect("read public profile signed out", true, req("GET", "PublicProfiles/alice", null));

await expect("first view of a listing", true, req("PATCH", "listingStats/L1", B, {views: 1}));
await expect("view of missing listing", false, req("PATCH", "listingStats/NOPE", B, {views: 1}));
await expect("next view (+1)", true, req("PATCH", "listingStats/L1", null, {views: 2}, ["views"]));
await expect("jump views (+10)", false, req("PATCH", "listingStats/L1", B, {views: 12}, ["views"]));
await expect("fake saves", false, req("PATCH", "listingStats/L1", B, {views: 3, saves: 99}, ["views", "saves"]));
await expect("stats read by stranger", false, req("GET", "listingStats/L1", B));
await expect("stats read by owner", true, req("GET", "listingStats/L1", A));

await expect("save a search", true, req("PATCH", "Users/bob/savedSearches/s1", B, {name: "Galle land", alerts: true, filter: {district: "Galle"}, createdAt: new Date()}));
await expect("save search with empty name", false, req("PATCH", "Users/bob/savedSearches/s2", B, {name: "", alerts: true, filter: {}}));
await expect("save search for someone else", false, req("PATCH", "Users/alice/savedSearches/s3", B, {name: "x", alerts: true, filter: {}}));

await expect("favourite with matching listingId", true, req("PATCH", "Users/bob/favorites/L1", B, {listingId: "L1", createdAt: new Date()}));
await expect("favourite with other listingId", false, req("PATCH", "Users/bob/favorites/L1", B, {listingId: "L2"}));

await expect("become an agent", true, req("PATCH", "Users/alice", A, {isAgent: true, agencyName: "Lanka Homes", bio: "Hi"}, ["isAgent", "agencyName", "bio"]));
await expect("bio over 500 characters", false, req("PATCH", "Users/alice", A, {bio: "x".repeat(501)}, ["bio"]));
await expect("make yourself admin", false, req("PATCH", "Users/alice", A, {role: "admin"}, ["role"]));

await expect("set boostedUntil on own listing", false, req("PATCH", "Listings/L1", A, {boostedUntil: new Date(Date.now() + 864e5)}, ["boostedUntil"]));
await expect("read active professional", true, req("GET", "professionals/p1", null));
await expect("read hidden professional", false, req("GET", "professionals/p2", null));
await expect("add professional as user", false, req("PATCH", "professionals/p3", A, {name: "Me", active: true}));

// ---------- second growth batch ----------
const listingDoc = (extra = {}) => ({
  name: "Plot block", description: "", price: 1000000, category: "Land", district: "Kandy", location: "",
  imageUrls: ["https://x/1.jpg"], features: [], userId: "alice", status: "approved",
  verificationStatus: "none", verified: false, featured: false, ...extra,
});
await admin("Listings/L2", listingDoc({plots: [{label: "Lot 1"}, {label: "Lot 2"}]}));
await expect("owner marks a plot sold", true,
  req("PATCH", "Listings/L2", A, {soldPlots: ["Lot 1"], updatedAt: new Date()}, ["soldPlots", "updatedAt"]));
await expect("stranger marks a plot sold", false, req("PATCH", "Listings/L2", B, {soldPlots: ["Lot 2"]}, ["soldPlots"]));
await expect("owner clears photo warning", false,
  req("PATCH", "Listings/L2", A, {photoWarning: false, status: "pending"}, ["photoWarning", "status"]));
await expect("new listing for rent", true,
  req("PATCH", "Listings/L3", A, listingDoc({status: "pending", purpose: "rent", pricePeriod: "month"})));
await expect("new listing with odd purpose", false,
  req("PATCH", "Listings/L4", A, listingDoc({status: "pending", purpose: "swap"})));
await expect("new listing pre-flagged safe", false,
  req("PATCH", "Listings/L5", A, listingDoc({status: "pending", photoWarning: false})));

await expect("sign up with free credits", false,
  req("PATCH", "Users/dave", token("dave"), {role: "user", status: "active", boostCredits: 99}));
await expect("sign up normally", true, req("PATCH", "Users/dave", token("dave"), {role: "user", status: "active"}));
await expect("give yourself credits", false, req("PATCH", "Users/alice", A, {boostCredits: 99}, ["boostCredits"]));
await expect("join an agency yourself", false, req("PATCH", "Users/alice", A, {agencyId: "ag1"}, ["agencyId"]));
await expect("save app language", true, req("PATCH", "Users/alice", A, {language: "si"}, ["language"]));
await expect("save unknown language", false, req("PATCH", "Users/alice", A, {language: "fr"}, ["language"]));

const offer = (extra = {}) => ({senderId: "bob", receiverId: "alice", text: "Offer", type: "offer", offerAmount: 900000, ...extra});
await expect("send an offer", true, req("PATCH", "chats/alice_bob/messages/m1", B, offer()));
await expect("offer of zero", false, req("PATCH", "chats/alice_bob/messages/m2", B, offer({offerAmount: 0})));
await expect("accept an offer", true, req("PATCH", "chats/alice_bob/messages/m3", A,
  {senderId: "alice", receiverId: "bob", text: "Accepted", type: "offer_reply", offerId: "m1", offerAction: "accepted"}));
await expect("reply with odd action", false, req("PATCH", "chats/alice_bob/messages/m4", A,
  {senderId: "alice", receiverId: "bob", text: "x", type: "offer_reply", offerId: "m1", offerAction: "maybe"}));

const wanted = (extra = {}) => ({userId: "bob", userName: "Bob", category: "Land", district: "Kandy", purpose: "sale",
  maxPrice: 5000000, note: "", status: "open", createdAt: new Date(), ...extra});
await expect("post wanted", true, req("PATCH", "wanted/w1", B, wanted()));
await expect("post wanted for someone else", false, req("PATCH", "wanted/w2", B, wanted({userId: "alice"})));
await expect("post wanted unverified", false, req("PATCH", "wanted/w3", Bunverified, wanted()));
await expect("post wanted with fake reach", false, req("PATCH", "wanted/w4", B, wanted({notifiedSellers: 500})));
await expect("read wanted signed out", true, req("GET", "wanted/w1", null));
await expect("close own wanted", true, req("PATCH", "wanted/w1", B, {status: "closed"}, ["status"]));
await expect("close someone else's wanted", false, req("PATCH", "wanted/w1", A, {status: "closed"}, ["status"]));

await admin("stats/landTrends", {districts: {}});
await expect("read trends signed out", true, req("GET", "stats/landTrends", null));
await expect("write trends", false, req("PATCH", "stats/landTrends", A, {districts: {}}));
await expect("add landmark as user", false, req("PATCH", "landmarks/k1", A, {name: "Exit", type: "expressway", lat: 7, lng: 80}));
await admin("landmarks/k1", {name: "Exit", type: "expressway", lat: 7, lng: 80});
await expect("read landmark signed out", true, req("GET", "landmarks/k1", null));

await admin("deedChecks/d1", {userId: "bob", listingId: "L1", amount: 7500, status: "paid"});
await expect("read own deed check", true, req("GET", "deedChecks/d1", B));
await expect("read someone else's deed check", false, req("GET", "deedChecks/d1", A));
await expect("book a deed check without paying", false,
  req("PATCH", "deedChecks/d2", B, {userId: "bob", listingId: "L1", amount: 0, status: "paid"}));
await expect("mark own check completed", false, req("PATCH", "deedChecks/d1", B, {status: "completed"}, ["status"]));

await admin("agencies/ag1", {name: "Team", ownerId: "alice", memberIds: ["alice"]});
await expect("member reads agency", true, req("GET", "agencies/ag1", A));
await expect("outsider reads agency", false, req("GET", "agencies/ag1", B));
await expect("add yourself to an agency", false,
  req("PATCH", "agencies/ag1", B, {memberIds: ["alice", "bob"]}, ["memberIds"]));
await expect("read photo hashes", false, req("GET", "photoHashes/h1", A));

console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
