/**
 * Pure helpers for wanted requests, market trends, credit packs, deed checks,
 * duplicate photos, bulk upload and the public website pages. Kept free of
 * Firebase so they can be unit tested.
 */
const {toPerches, num} = require("./growth");

// ---------------------------------------------------------------------------
// wanted requests ("I'm looking for 10-20 perches in Kandy under Rs 5M")
// ---------------------------------------------------------------------------

const CATEGORIES = ["Land", "House", "Apartment", "Commercial"];
const DISTRICTS = [
  "Ampara", "Anuradhapura", "Badulla", "Batticaloa", "Colombo", "Galle", "Gampaha", "Hambantota", "Jaffna",
  "Kalutara", "Kandy", "Kegalle", "Kilinochchi", "Kurunegala", "Mannar", "Matale", "Matara", "Monaragala",
  "Mullaitivu", "Nuwara Eliya", "Polonnaruwa", "Puttalam", "Ratnapura", "Trincomalee", "Vavuniya",
];
const PURPOSES = ["sale", "rent", "lease"];

/** Cleans a wanted request from the app, or throws with a reason. */
function validateWanted(data) {
  const d = data || {};
  const category = CATEGORIES.includes(d.category) ? d.category : null;
  if (!category) throw new Error("Choose a property type.");
  const district = String(d.district || "").trim().slice(0, 60);
  if (!district) throw new Error("Choose a district.");
  const purpose = PURPOSES.includes(d.purpose) ? d.purpose : "sale";
  const maxPrice = num(d.maxPrice);
  const minPerches = num(d.minPerches);
  const note = String(d.note || "").trim().slice(0, 500);
  return {
    category,
    district,
    purpose,
    maxPrice: maxPrice && maxPrice > 0 ? maxPrice : null,
    minPerches: minPerches && minPerches > 0 ? minPerches : null,
    note,
  };
}

/** Whether a live listing fits what a buyer asked for. */
function wantedMatches(wanted, listing) {
  const w = wanted || {};
  const l = listing || {};
  if (l.status !== "approved") return false;
  if (w.category && l.category !== w.category) return false;
  if (w.district && l.district !== w.district) return false;
  if ((l.purpose || "sale") !== (w.purpose || "sale")) return false;
  const price = Number(l.price) || 0;
  if (w.maxPrice && price > 0 && price > w.maxPrice) return false;
  if (w.minPerches) {
    const perches = toPerches(l.landSize, l.landSizeUnit || "perches");
    if (perches !== null && perches < w.minPerches) return false;
  }
  return true;
}

/** "House for rent in Kandy, up to Rs 80,000" for notifications and cards. */
function describeWanted(w) {
  const what = {Land: "Land", House: "A house", Apartment: "An apartment", Commercial: "Commercial property"};
  const forWhat = w.purpose === "rent" ? " to rent" : w.purpose === "lease" ? " to lease" : "";
  let text = `${what[w.category] || "Property"}${forWhat} in ${w.district}`;
  if (w.minPerches) text += `, at least ${w.minPerches} perches`;
  if (w.maxPrice) text += `, up to Rs ${Math.round(w.maxPrice).toLocaleString("en-US")}`;
  return text;
}

// ---------------------------------------------------------------------------
// market trends: median land price per perch by district and month
// ---------------------------------------------------------------------------

function median(values) {
  const v = values.filter((x) => Number.isFinite(x)).sort((a, b) => a - b);
  if (!v.length) return null;
  const mid = Math.floor(v.length / 2);
  return v.length % 2 ? v[mid] : (v[mid - 1] + v[mid]) / 2;
}

function monthKey(date) {
  return `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(2, "0")}`;
}

/**
 * {district: {month: {median, count}}} over the last [months] months, from
 * land listings for sale that have a price and a size. Months with fewer
 * than [minCount] listings are left out so one odd listing can't set a trend.
 */
function landTrends(listings, {now = new Date(), months = 12, minCount = 3} = {}) {
  const start = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() - months + 1, 1));
  const buckets = {};
  for (const l of listings || []) {
    if (l.category !== "Land" || (l.purpose || "sale") !== "sale") continue;
    if (!["approved", "sold"].includes(l.status)) continue;
    const created = l.createdAt instanceof Date ? l.createdAt : null;
    if (!created || created < start) continue;
    const perches = toPerches(l.landSize, l.landSizeUnit || "perches");
    const price = Number(l.price);
    if (!perches || !(price > 0) || !l.district) continue;
    const key = monthKey(created);
    ((buckets[l.district] ||= {})[key] ||= []).push(price / perches);
  }
  const result = {};
  for (const [district, byMonth] of Object.entries(buckets)) {
    for (const [month, values] of Object.entries(byMonth)) {
      if (values.length < minCount) continue;
      (result[district] ||= {})[month] = {median: Math.round(median(values)), count: values.length};
    }
  }
  return result;
}

// ---------------------------------------------------------------------------
// paid extras: boost credit packs and document checks
// ---------------------------------------------------------------------------

const DEFAULT_CREDIT_PACKS = Object.freeze([
  {credits: 5, priceLkr: 6000},
  {credits: 12, priceLkr: 12600},
  {credits: 30, priceLkr: 27000},
]);
const DEFAULT_DEED_CHECK_FEE = 7500;
const CREDIT_DAYS = 7;

function creditPacks(raw) {
  if (!Array.isArray(raw)) return DEFAULT_CREDIT_PACKS.map((p) => ({...p}));
  const packs = raw
    .map((p) => ({credits: Math.round(Number(p && p.credits)), priceLkr: Number(p && p.priceLkr)}))
    .filter((p) => p.credits > 0 && p.credits <= 500 && p.priceLkr > 0 && p.priceLkr <= 1000000);
  return packs.length ? packs.sort((a, b) => a.credits - b.credits) : DEFAULT_CREDIT_PACKS.map((p) => ({...p}));
}

function deedCheckFee(raw) {
  const n = Number(raw);
  return n > 0 && n <= 1000000 ? n : DEFAULT_DEED_CHECK_FEE;
}

const DEED_CHECK_STATUSES = ["paid", "assigned", "in_progress", "completed", "cancelled"];

function deedCheckStatusLabel(status) {
  return {
    paid: "Booked",
    assigned: "A lawyer has been assigned",
    in_progress: "The lawyer is checking the documents",
    completed: "The report is ready",
    cancelled: "Cancelled",
  }[status] || status;
}

// ---------------------------------------------------------------------------
// duplicate photos
// ---------------------------------------------------------------------------

/**
 * Object path inside the bucket for a Firebase Storage download URL
 * (…/o/listings%2Fabc%2Fphoto.jpg?alt=media…), or null for other URLs.
 */
function storagePathFromUrl(url) {
  const m = /\/o\/([^?#]+)/.exec(String(url || ""));
  if (!m) return null;
  try {
    return decodeURIComponent(m[1]);
  } catch (_) {
    return null;
  }
}

/** Firestore-safe document id for an md5 hash (base64 has "/" and "+"). */
function hashId(md5) {
  return String(md5 || "").replace(/\//g, "_").replace(/\+/g, "-").replace(/=+$/, "");
}

// ---------------------------------------------------------------------------
// bulk upload (CSV rows parsed in the app, checked again here)
// ---------------------------------------------------------------------------

const UNITS = ["perches", "acres", "hectares", "sqft"];

/** A listing document from one bulk-upload row, or throws with a reason. */
function listingFromRow(row, owner) {
  const r = row || {};
  const name = String(r.title || "").trim();
  if (name.length < 3 || name.length > 120) throw new Error("Title must be 3 to 120 characters.");
  const category = CATEGORIES.find((c) => c.toLowerCase() === String(r.category || "").trim().toLowerCase());
  if (!category) throw new Error("Category must be Land, House, Apartment or Commercial.");
  const purpose = PURPOSES.includes(String(r.purpose || "sale").trim().toLowerCase()) ?
    String(r.purpose || "sale").trim().toLowerCase() : null;
  if (!purpose) throw new Error("Purpose must be sale, rent or lease.");
  const price = num(String(r.price || "").replace(/,/g, ""));
  if (price === null || price < 0) throw new Error("Price must be a number.");
  const district = String(r.district || "").trim();
  if (!district || district.length > 60) throw new Error("District is required.");
  const images = String(r.photos || "").split(/[|\s]+/).map((s) => s.trim()).filter((s) => /^https:\/\//.test(s));
  if (!images.length) throw new Error("Add at least one photo link (https://…).");
  const size = num(r.size);
  const unit = UNITS.includes(String(r.unit || "perches").trim().toLowerCase()) ?
    String(r.unit || "perches").trim().toLowerCase() : "perches";
  return {
    name,
    description: String(r.description || "").trim().slice(0, 5000),
    category,
    purpose,
    pricePeriod: purpose === "sale" ? "total" : "month",
    price,
    currency: "LKR",
    priceNegotiable: false,
    landSize: size && size > 0 ? size : null,
    landSizeUnit: unit,
    district,
    location: String(r.location || "").trim().slice(0, 200),
    imageUrls: images.slice(0, 10),
    features: [],
    plots: [],
    userId: owner.uid,
    ownerName: owner.name || "",
    ownerPhotoUrl: owner.photoUrl || null,
    status: "pending",
    verificationStatus: "none",
    verified: false,
    featured: false,
  };
}

// ---------------------------------------------------------------------------
// public website: browse pages and sitemap
// ---------------------------------------------------------------------------

function slugify(text) {
  return String(text || "").toLowerCase().normalize("NFKD").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
}

/** Parses /browse, /browse/kandy, /browse/kandy/land into a filter. */
function browseFilter(path, districts) {
  const parts = String(path || "").split("/").filter(Boolean);
  if (parts[0] === "browse") parts.shift();
  const filter = {district: null, category: null};
  for (const part of parts.slice(0, 2)) {
    const d = (districts || []).find((x) => slugify(x) === part);
    const c = CATEGORIES.find((x) => slugify(x) === part);
    if (d && !filter.district) filter.district = d;
    else if (c && !filter.category) filter.category = c;
    else return null;
  }
  return filter;
}

function escapeXml(s) {
  return String(s).replace(/[<>&'"]/g, (c) => ({"<": "&lt;", ">": "&gt;", "&": "&amp;", "'": "&apos;", "\"": "&quot;"}[c]));
}

function sitemapXml(baseUrl, entries) {
  const urls = entries
    .map((e) => `<url><loc>${escapeXml(baseUrl + e.path)}</loc>${e.lastmod ? `<lastmod>${e.lastmod}</lastmod>` : ""}</url>`)
    .join("");
  return `<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${urls}</urlset>`;
}

module.exports = {
  CATEGORIES,
  DISTRICTS,
  validateWanted,
  wantedMatches,
  describeWanted,
  median,
  monthKey,
  landTrends,
  DEFAULT_CREDIT_PACKS,
  CREDIT_DAYS,
  creditPacks,
  DEFAULT_DEED_CHECK_FEE,
  deedCheckFee,
  DEED_CHECK_STATUSES,
  deedCheckStatusLabel,
  storagePathFromUrl,
  hashId,
  listingFromRow,
  slugify,
  browseFilter,
  sitemapXml,
};
