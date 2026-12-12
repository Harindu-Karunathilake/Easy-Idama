"use strict";

// Pure helpers for saved-search alerts, price-drop alerts, boosted listings,
// public seller profiles, ratings and reply times. No Firebase imports, so
// they are unit-testable (functions/test/growth.test.js).

// ---------------------------------------------------------------------------
// saved searches
// ---------------------------------------------------------------------------

const PERCHES_PER_UNIT = Object.freeze({perches: 1, acres: 160, sqft: 1 / 272.25});

function toPerches(size, unit) {
  const n = Number(size);
  if (!Number.isFinite(n) || n <= 0) return null;
  return n * (PERCHES_PER_UNIT[unit] || 1);
}

function num(value) {
  const n = Number(value);
  return value === null || value === undefined || value === "" || !Number.isFinite(n) ? null : n;
}

function listingSearchText(l) {
  const features = Array.isArray(l.features) ? l.features.join(" ") : "";
  return [l.name, l.description, l.location, l.district, l.category, features]
    .map((s) => String(s || ""))
    .join(" ")
    .toLowerCase();
}

/**
 * True when a listing matches a saved search's filter. Mirrors
 * ListingFilter.apply in the app (lib/models/listing_filter.dart).
 */
function matchesSearch(filter, listing) {
  const f = filter || {};
  const l = listing || {};
  if (f.category && l.category !== f.category) return false;
  if (f.district && l.district !== f.district) return false;
  if (f.verifiedOnly === true && l.verificationStatus !== "verified") return false;
  if (f.purpose && (l.purpose || "sale") !== f.purpose) return false;

  const price = Number(l.price) || 0;
  const minPrice = num(f.minPrice);
  const maxPrice = num(f.maxPrice);
  if (minPrice !== null && (price <= 0 || price < minPrice)) return false;
  if (maxPrice !== null && (price <= 0 || price > maxPrice)) return false;

  const minPerches = num(f.minPerches);
  const maxPerches = num(f.maxPerches);
  if (minPerches !== null || maxPerches !== null) {
    const perches = toPerches(l.landSize, l.landSizeUnit || "perches");
    if (perches === null) return false;
    if (minPerches !== null && perches < minPerches) return false;
    if (maxPerches !== null && perches > maxPerches) return false;
  }

  const words = String(f.query || "").toLowerCase().split(/\s+/).filter(Boolean);
  if (words.length) {
    const text = listingSearchText(l);
    if (!words.every((w) => text.includes(w))) return false;
  }
  return true;
}

/** A listing just went live for the first time (or again after review). */
function becameLive(before, after) {
  return (before || {}).status !== "approved" && (after || {}).status === "approved";
}

/** Price lowered on a live listing. Returns {from, to} or null. */
function priceDrop(before, after) {
  if (!after || after.status !== "approved") return null;
  const from = Number((before || {}).price);
  const to = Number(after.price);
  if (!(from > 0) || !(to > 0) || to >= from) return null;
  return {from, to};
}

function formatLkr(value) {
  const n = Math.round(Number(value) || 0);
  return `Rs ${n.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ",")}`;
}

// ---------------------------------------------------------------------------
// boosted (paid featured) listings
// ---------------------------------------------------------------------------

const DEFAULT_BOOST_PLANS = Object.freeze([
  {days: 7, priceLkr: 1500},
  {days: 30, priceLkr: 4500},
]);

/**
 * Boost plans from config/public.boostPlans ({"7": 1500, "30": 4500}).
 * Invalid entries are ignored; falls back to the defaults.
 */
function boostPlans(raw) {
  if (!raw || typeof raw !== "object") return DEFAULT_BOOST_PLANS.slice();
  const plans = Object.entries(raw)
    .map(([days, price]) => ({days: Number(days), priceLkr: Number(price)}))
    .filter((p) => Number.isInteger(p.days) && p.days >= 1 && p.days <= 90 &&
      Number.isFinite(p.priceLkr) && p.priceLkr > 0)
    .sort((a, b) => a.days - b.days);
  return plans.length ? plans : DEFAULT_BOOST_PLANS.slice();
}

/** New end date: extends a running boost, otherwise starts now. */
function boostEnd(currentEnd, now, days) {
  const start = currentEnd instanceof Date && currentEnd > now ? currentEnd : now;
  return new Date(start.getTime() + days * 24 * 60 * 60 * 1000);
}

// ---------------------------------------------------------------------------
// public profiles, ratings and reply times
// ---------------------------------------------------------------------------

function clip(value, max) {
  const s = typeof value === "string" ? value.trim() : "";
  return s.length > max ? s.slice(0, max) : s;
}

/** The public part of a Users document (Users are private to their owner). */
function publicProfileFromUser(user) {
  const u = user || {};
  const isAgent = u.isAgent === true;
  return {
    name: clip(u.name, 80) || "Easy Idama user",
    photoUrl: typeof u.profileImageUrl === "string" && u.profileImageUrl ? u.profileImageUrl : null,
    isAgent,
    agencyName: isAgent ? clip(u.agencyName, 80) : "",
    bio: clip(u.bio, 500),
    joinedAt: u.createdAt || null,
    phoneVerified: u.phoneVerified === true,
    agencyId: typeof u.agencyId === "string" && u.agencyId ? u.agencyId : null,
  };
}

function sameProfile(a, b) {
  const keys = ["name", "photoUrl", "isAgent", "agencyName", "bio", "phoneVerified", "agencyId"];
  return keys.every((k) => (a || {})[k] === (b || {})[k]);
}

/** {ratingCount, ratingAverage} from a list of 1-5 ratings. */
function ratingSummary(ratings) {
  const valid = (ratings || []).map(Number).filter((r) => Number.isInteger(r) && r >= 1 && r <= 5);
  if (!valid.length) return {ratingCount: 0, ratingAverage: 0};
  const avg = valid.reduce((a, b) => a + b, 0) / valid.length;
  return {ratingCount: valid.length, ratingAverage: Math.round(avg * 10) / 10};
}

const MAX_REPLY_MINUTES = 7 * 24 * 60;

/**
 * Minutes between the other person's message and this reply, or null when
 * this isn't a reply (same sender, or missing times). Capped at a week so one
 * forgotten thread doesn't dominate the average.
 */
function replyMinutes(previous, current) {
  if (!previous || !current) return null;
  if (!previous.senderId || previous.senderId === current.senderId) return null;
  const a = previous.sentAt instanceof Date ? previous.sentAt.getTime() : NaN;
  const b = current.sentAt instanceof Date ? current.sentAt.getTime() : NaN;
  if (!Number.isFinite(a) || !Number.isFinite(b) || b < a) return null;
  return Math.min(Math.round((b - a) / 60000), MAX_REPLY_MINUTES);
}

module.exports = {
  toPerches,
  num,
  matchesSearch,
  becameLive,
  priceDrop,
  formatLkr,
  DEFAULT_BOOST_PLANS,
  boostPlans,
  boostEnd,
  publicProfileFromUser,
  sameProfile,
  ratingSummary,
  replyMinutes,
  MAX_REPLY_MINUTES,
};
