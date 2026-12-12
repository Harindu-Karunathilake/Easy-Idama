const test = require("node:test");
const assert = require("node:assert/strict");
const market = require("../src/market");
const i18n = require("../src/i18n");
const share = require("../src/share");
const growth = require("../src/growth");

const live = (extra = {}) => ({
  status: "approved", category: "Land", district: "Kandy", purpose: "sale",
  price: 5000000, landSize: 20, landSizeUnit: "perches", ...extra,
});

test("validateWanted cleans input and rejects missing fields", () => {
  const w = market.validateWanted({category: "House", district: " Kandy ", purpose: "rent", maxPrice: "80000", note: "x"});
  assert.deepEqual(w, {category: "House", district: "Kandy", purpose: "rent", maxPrice: 80000, minPerches: null, note: "x"});
  assert.throws(() => market.validateWanted({district: "Kandy"}), /property type/);
  assert.throws(() => market.validateWanted({category: "Land"}), /district/);
  assert.equal(market.validateWanted({category: "Land", district: "Galle", purpose: "swap"}).purpose, "sale");
});

test("wantedMatches checks type, place, purpose, budget and size", () => {
  const w = {category: "Land", district: "Kandy", purpose: "sale", maxPrice: 6000000, minPerches: 15};
  assert.equal(market.wantedMatches(w, live()), true);
  assert.equal(market.wantedMatches(w, live({status: "pending"})), false);
  assert.equal(market.wantedMatches(w, live({district: "Galle"})), false);
  assert.equal(market.wantedMatches(w, live({purpose: "rent"})), false);
  assert.equal(market.wantedMatches(w, live({price: 7000000})), false);
  assert.equal(market.wantedMatches(w, live({landSize: 10})), false);
  // Price on request and older listings without a purpose still match.
  assert.equal(market.wantedMatches(w, live({price: 0, purpose: undefined})), true);
});

test("describeWanted reads naturally", () => {
  assert.equal(
    market.describeWanted({category: "House", district: "Kandy", purpose: "rent", maxPrice: 80000}),
    "A house to rent in Kandy, up to Rs 80,000",
  );
  assert.equal(market.describeWanted({category: "Land", district: "Galle", minPerches: 10}), "Land in Galle, at least 10 perches");
});

test("landTrends gives monthly medians and hides thin months", () => {
  const now = new Date(Date.UTC(2026, 11, 12));
  const at = (m, d = 5) => new Date(Date.UTC(2026, m, d));
  const listings = [
    live({createdAt: at(10), price: 2000000}), // 100k/perch
    live({createdAt: at(10), price: 3000000}), // 150k
    live({createdAt: at(10), price: 4000000, status: "sold"}), // 200k
    live({createdAt: at(11), price: 4000000}), // only 1 in December: hidden
    live({createdAt: at(10), category: "House"}), // not land
    live({createdAt: at(10), purpose: "rent"}), // not for sale
    live({createdAt: at(10), status: "pending"}),
    live({createdAt: new Date(Date.UTC(2024, 0, 1))}), // too old
  ];
  assert.deepEqual(market.landTrends(listings, {now}), {Kandy: {"2026-11": {median: 150000, count: 3}}});
  assert.equal(market.median([1, 2, 3, 4]), 2.5);
  assert.equal(market.median([]), null);
});

test("credit packs and deed check fee fall back to defaults", () => {
  assert.deepEqual(market.creditPacks(null), market.DEFAULT_CREDIT_PACKS);
  assert.deepEqual(market.creditPacks([{credits: 10, priceLkr: 9000}, {credits: -1, priceLkr: 5}]), [{credits: 10, priceLkr: 9000}]);
  assert.deepEqual(market.creditPacks([{credits: 0}]), market.DEFAULT_CREDIT_PACKS);
  assert.equal(market.deedCheckFee(9000), 9000);
  assert.equal(market.deedCheckFee("x"), market.DEFAULT_DEED_CHECK_FEE);
  assert.equal(market.deedCheckStatusLabel("completed"), "The report is ready");
});

test("storage paths and hash ids for duplicate photos", () => {
  const url = "https://firebasestorage.googleapis.com/v0/b/x.appspot.com/o/listings%2Fabc%2F1.jpg?alt=media&token=t";
  assert.equal(market.storagePathFromUrl(url), "listings/abc/1.jpg");
  assert.equal(market.storagePathFromUrl("https://example.com/a.jpg"), null);
  assert.equal(market.hashId("ab/c+d=="), "ab_c-d");
});

test("listingFromRow builds a pending listing or explains the problem", () => {
  const owner = {uid: "u1", name: "Agent"};
  const row = {
    title: "20 perch land", category: "land", purpose: "Rent", price: "85,000", district: "Kandy",
    size: "20", unit: "perches", photos: "https://a/1.jpg | https://a/2.jpg http://insecure/3.jpg",
  };
  const l = market.listingFromRow(row, owner);
  assert.equal(l.category, "Land");
  assert.equal(l.purpose, "rent");
  assert.equal(l.pricePeriod, "month");
  assert.equal(l.price, 85000);
  assert.deepEqual(l.imageUrls, ["https://a/1.jpg", "https://a/2.jpg"]);
  assert.equal(l.status, "pending");
  assert.equal(l.userId, "u1");
  assert.equal(l.featured, false);
  assert.throws(() => market.listingFromRow({...row, title: "ab"}, owner), /Title/);
  assert.throws(() => market.listingFromRow({...row, category: "Boat"}, owner), /Category/);
  assert.throws(() => market.listingFromRow({...row, photos: ""}, owner), /photo/);
  assert.throws(() => market.listingFromRow({...row, price: "lots"}, owner), /Price/);
});

test("browseFilter parses district and type slugs", () => {
  const d = market.DISTRICTS;
  assert.deepEqual(market.browseFilter("/browse", d), {district: null, category: null});
  assert.deepEqual(market.browseFilter("/browse/nuwara-eliya/land", d), {district: "Nuwara Eliya", category: "Land"});
  assert.deepEqual(market.browseFilter("/browse/apartment", d), {district: null, category: "Apartment"});
  assert.equal(market.browseFilter("/browse/atlantis", d), null);
  assert.equal(market.DISTRICTS.length, 25);
});

test("sitemap escapes urls", () => {
  const xml = market.sitemapXml("https://x.lk", [{path: "/browse"}, {path: "/l/a&b", lastmod: "2026-12-01"}]);
  assert.match(xml, /<loc>https:\/\/x.lk\/browse<\/loc>/);
  assert.match(xml, /a&amp;b/);
  assert.match(xml, /<lastmod>2026-12-01<\/lastmod>/);
});

test("every message exists in every language with the same placeholders", () => {
  const placeholders = (s) => (s.match(/\{\w+\}/g) || []).sort().join(",");
  for (const [key, entry] of Object.entries(i18n.MESSAGES)) {
    for (const lang of i18n.LANGUAGES) {
      assert.ok(entry[lang], `${key} ${lang}`);
      assert.equal(placeholders(entry[lang].join(" ")), placeholders(entry.en.join(" ")), `${key} ${lang}`);
    }
  }
  assert.deepEqual(i18n.message("listing_approved", "fr", {name: "X"}), {
    title: "Your listing is live", body: "X is now visible to buyers.",
  });
  assert.match(i18n.message("listing_approved", "si", {name: "X"}).body, /^X /);
  assert.throws(() => i18n.message("nope", "en"), /Unknown/);
});

test("share cards show rent per month", () => {
  const card = share.listingCard("a", {name: "Annex", category: "House", purpose: "rent", pricePeriod: "month", price: 85000});
  assert.equal(card.price, "Rs 85,000 / month");
  assert.equal(card.purpose, "For rent");
  assert.match(card.description, /House for rent/);
});

test("saved searches can be limited to rentals", () => {
  assert.equal(growth.matchesSearch({purpose: "rent"}, live({purpose: "rent"})), true);
  assert.equal(growth.matchesSearch({purpose: "rent"}, live()), false);
  assert.equal(growth.matchesSearch({purpose: "sale"}, live({purpose: undefined})), true);
});

test("public profiles carry the phone badge and agency", () => {
  const p = growth.publicProfileFromUser({name: "A", phoneVerified: true, agencyId: "ag1"});
  assert.equal(p.phoneVerified, true);
  assert.equal(p.agencyId, "ag1");
  assert.equal(growth.sameProfile(p, {...p, phoneVerified: false}), false);
});
