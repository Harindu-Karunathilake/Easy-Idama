"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const share = require("../src/share");

const listing = {
  name: "Hill-view land near Kandy town",
  category: "Land",
  price: 4500000,
  currency: "LKR",
  priceNegotiable: true,
  landSize: 20,
  landSizeUnit: "perches",
  district: "Kandy",
  location: "Gurudeniya",
  features: ["Clear deed", "Electricity", "Motorable road"],
  imageUrls: ["https://example.com/a.jpg", "https://example.com/b.jpg"],
  description: "A quiet block\nwith views.",
  status: "approved",
  verificationStatus: "verified",
};

test("formatPrice and formatSize match the app", () => {
  assert.equal(share.formatPrice(4500000), "Rs 4,500,000");
  assert.equal(share.formatPrice(0), "Price on request");
  assert.equal(share.formatPrice(1200, "USD"), "USD 1,200");
  assert.equal(share.formatSize(20, "perches"), "20 perches");
  assert.equal(share.formatSize(1, "acres"), "1 acre");
  assert.equal(share.formatSize(1.5, "acres"), "1.5 acres");
  assert.equal(share.formatSize(1150, "sqft"), "1,150 sq ft");
  assert.equal(share.formatSize(null, "perches"), "");
});

test("listingCard puts every key detail in the card", () => {
  const card = share.listingCard("abc", listing);
  assert.equal(card.cardTitle, "Rs 4,500,000 · Hill-view land near Kandy town");
  assert.match(card.description, /^Land · 20 perches · Gurudeniya, Kandy · ✓ Verified · Negotiable/);
  assert.match(card.description, /Clear deed, Electricity, Motorable road/);
  assert.match(card.description, /A quiet block with views\./);
  assert.equal(card.image, "https://example.com/a.jpg");
  assert.equal(card.pricePerPerch, "Rs 225K / perch");
});

test("sold listings say so and drop 'Negotiable'", () => {
  const card = share.listingCard("abc", {...listing, status: "sold"});
  assert.ok(card.cardTitle.startsWith("SOLD · "));
  assert.doesNotMatch(card.description, /Negotiable/);
});

test("long descriptions are trimmed for the card", () => {
  const card = share.listingCard("abc", {...listing, description: "word ".repeat(200)});
  assert.ok(card.description.length <= 300);
  assert.ok(card.description.endsWith("…"));
});

test("the page carries Open Graph and Twitter tags", () => {
  const card = share.listingCard("abc", listing);
  const html = share.renderListingPage(card, {
    pageUrl: "https://site.test/l/abc",
    appUrl: "easyidama://app/l/abc",
    storeUrl: "https://play.test",
  });
  assert.match(html, /<meta property="og:title" content="Rs 4,500,000 · Hill-view land near Kandy town">/);
  assert.match(html, /<meta property="og:image" content="https:\/\/example.com\/a.jpg">/);
  assert.match(html, /<meta property="og:url" content="https:\/\/site.test\/l\/abc">/);
  assert.match(html, /<meta name="twitter:card" content="summary_large_image">/);
  assert.match(html, /href="easyidama:\/\/app\/l\/abc"/);
});

test("user text is escaped", () => {
  const card = share.listingCard("abc", {...listing, name: `<script>alert("x")</script>`});
  const html = share.renderListingPage(card, {pageUrl: "u", appUrl: "a", storeUrl: "s"});
  assert.doesNotMatch(html, /<script>/);
  assert.match(html, /&lt;script&gt;/);
});

test("non-http image URLs are ignored", () => {
  const card = share.listingCard("abc", {...listing, imageUrls: ["javascript:alert(1)"]});
  assert.equal(card.image, "");
});

test("listingIdFromPath accepts only listing paths", () => {
  assert.equal(share.listingIdFromPath("/l/abc_123-X"), "abc_123-X");
  assert.equal(share.listingIdFromPath("/l/abc/"), "abc");
  assert.equal(share.listingIdFromPath("/l/"), null);
  assert.equal(share.listingIdFromPath("/l/../secret"), null);
  assert.equal(share.listingIdFromPath("/x/abc"), null);
});

test("only approved and sold listings are public", () => {
  assert.ok(share.PUBLIC_STATUSES.has("approved"));
  assert.ok(share.PUBLIC_STATUSES.has("sold"));
  assert.ok(!share.PUBLIC_STATUSES.has("pending"));
  assert.ok(!share.PUBLIC_STATUSES.has("rejected"));
});
