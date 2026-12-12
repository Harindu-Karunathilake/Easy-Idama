"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const g = require("../src/growth");

const listing = {
  name: "Hill-view land near Kandy town",
  description: "Quiet block with a clear deed",
  category: "Land",
  district: "Kandy",
  location: "Gurudeniya",
  price: 4500000,
  landSize: 20,
  landSizeUnit: "perches",
  features: ["Electricity", "Road access"],
  verificationStatus: "none",
  status: "approved",
};

test("matchesSearch: empty filter matches everything", () => {
  assert.equal(g.matchesSearch({}, listing), true);
  assert.equal(g.matchesSearch(null, listing), true);
});

test("matchesSearch: category, district and verified", () => {
  assert.equal(g.matchesSearch({category: "Land", district: "Kandy"}, listing), true);
  assert.equal(g.matchesSearch({category: "House"}, listing), false);
  assert.equal(g.matchesSearch({district: "Galle"}, listing), false);
  assert.equal(g.matchesSearch({verifiedOnly: true}, listing), false);
  assert.equal(g.matchesSearch({verifiedOnly: true}, {...listing, verificationStatus: "verified"}), true);
});

test("matchesSearch: price range ignores listings without a price", () => {
  assert.equal(g.matchesSearch({maxPrice: 5000000}, listing), true);
  assert.equal(g.matchesSearch({maxPrice: 4000000}, listing), false);
  assert.equal(g.matchesSearch({minPrice: 5000000}, listing), false);
  assert.equal(g.matchesSearch({maxPrice: 5000000}, {...listing, price: 0}), false);
  assert.equal(g.matchesSearch({minPrice: null, maxPrice: ""}, listing), true);
});

test("matchesSearch: size in perches converts acres and square feet", () => {
  assert.equal(g.matchesSearch({minPerches: 15, maxPerches: 25}, listing), true);
  assert.equal(g.matchesSearch({minPerches: 100}, {...listing, landSize: 1, landSizeUnit: "acres"}), true);
  assert.equal(g.matchesSearch({maxPerches: 10}, {...listing, landSize: 2722.5, landSizeUnit: "sqft"}), true);
  assert.equal(g.matchesSearch({minPerches: 1}, {...listing, landSize: null}), false);
});

test("matchesSearch: every keyword must appear", () => {
  assert.equal(g.matchesSearch({query: "kandy deed"}, listing), true);
  assert.equal(g.matchesSearch({query: "ROAD access"}, listing), true);
  assert.equal(g.matchesSearch({query: "kandy beach"}, listing), false);
});

test("becameLive and priceDrop", () => {
  assert.equal(g.becameLive({status: "pending"}, {status: "approved"}), true);
  assert.equal(g.becameLive({status: "approved"}, {status: "approved"}), false);
  assert.deepEqual(g.priceDrop({price: 5000000}, {status: "approved", price: 4500000}), {from: 5000000, to: 4500000});
  assert.equal(g.priceDrop({price: 4000000}, {status: "approved", price: 4500000}), null);
  assert.equal(g.priceDrop({price: 5000000}, {status: "pending", price: 4500000}), null);
  assert.equal(g.priceDrop({price: 0}, {status: "approved", price: 4500000}), null);
  assert.equal(g.formatLkr(4500000), "Rs 4,500,000");
});

test("boostPlans reads config and falls back to defaults", () => {
  assert.deepEqual(g.boostPlans(undefined), g.DEFAULT_BOOST_PLANS);
  assert.deepEqual(g.boostPlans({"30": 5000, "7": 1200}), [{days: 7, priceLkr: 1200}, {days: 30, priceLkr: 5000}]);
  assert.deepEqual(g.boostPlans({"0": 100, "abc": 5, "14": -1}), g.DEFAULT_BOOST_PLANS);
});

test("boostEnd extends a running boost and restarts an expired one", () => {
  const now = new Date("2026-12-01T00:00:00Z");
  const day = 24 * 60 * 60 * 1000;
  assert.equal(g.boostEnd(null, now, 7).getTime(), now.getTime() + 7 * day);
  const running = new Date(now.getTime() + 3 * day);
  assert.equal(g.boostEnd(running, now, 7).getTime(), running.getTime() + 7 * day);
  const old = new Date(now.getTime() - 3 * day);
  assert.equal(g.boostEnd(old, now, 30).getTime(), now.getTime() + 30 * day);
});

test("publicProfileFromUser keeps only public fields", () => {
  const p = g.publicProfileFromUser({
    name: "  Amaya Perera ", email: "secret@example.com", phone: "0771234567",
    profileImageUrl: "https://x/y.jpg", isAgent: false, agencyName: "Ignored", bio: "Hi",
  });
  assert.deepEqual(Object.keys(p).sort(), [
    "agencyId", "agencyName", "bio", "isAgent", "joinedAt", "name", "phoneVerified", "photoUrl",
  ]);
  assert.equal(p.name, "Amaya Perera");
  assert.equal(p.agencyName, "");
  assert.equal(g.publicProfileFromUser({isAgent: true, agencyName: "Lanka Homes"}).agencyName, "Lanka Homes");
  assert.equal(g.publicProfileFromUser({}).name, "Easy Idama user");
  assert.equal(g.sameProfile(p, {...p}), true);
  assert.equal(g.sameProfile(p, {...p, bio: "Changed"}), false);
});

test("ratingSummary averages valid ratings to one decimal", () => {
  assert.deepEqual(g.ratingSummary([]), {ratingCount: 0, ratingAverage: 0});
  assert.deepEqual(g.ratingSummary([5, 4, 4]), {ratingCount: 3, ratingAverage: 4.3});
  assert.deepEqual(g.ratingSummary([5, 0, 6, "x", 3]), {ratingCount: 2, ratingAverage: 4});
});

test("replyMinutes only counts replies to the other person", () => {
  const t = (iso) => new Date(iso);
  const buyer = {senderId: "b", sentAt: t("2026-12-01T10:00:00Z")};
  const reply = {senderId: "s", sentAt: t("2026-12-01T10:45:00Z")};
  assert.equal(g.replyMinutes(buyer, reply), 45);
  assert.equal(g.replyMinutes({...buyer, senderId: "s"}, reply), null);
  assert.equal(g.replyMinutes(null, reply), null);
  assert.equal(g.replyMinutes(buyer, {senderId: "s", sentAt: null}), null);
  const late = {senderId: "s", sentAt: t("2026-12-20T10:00:00Z")};
  assert.equal(g.replyMinutes(buyer, late), g.MAX_REPLY_MINUTES);
});
