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

console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
