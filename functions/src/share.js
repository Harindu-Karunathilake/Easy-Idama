"use strict";

/**
 * Public share pages for listings: https://<site>/l/<listingId>
 *
 * Social apps (WhatsApp, Facebook, X, LinkedIn, Telegram, Viber) read the
 * Open Graph and Twitter tags in the page head and draw a link card: the
 * cover photo, the title (price and name) and a description with the type,
 * size, location, verified status and key features. People who tap the link
 * get a small page with the same details and buttons to open the app.
 *
 * Everything here is pure (no Firebase calls) so it can be unit tested.
 */

const SIZE_LABELS = {
  perches: ["perch", "perches"],
  acres: ["acre", "acres"],
  sqft: ["sq ft", "sq ft"],
};
const PERCHES_PER_UNIT = {perches: 1, acres: 160, sqft: 1 / 272.25};

/** Statuses that may be shown to the public. Pending/rejected stay private. */
const PUBLIC_STATUSES = new Set(["approved", "sold"]);

function str(v) {
  return typeof v === "string" ? v.trim() : "";
}

function num(v) {
  return typeof v === "number" && Number.isFinite(v) ? v : null;
}

function groupDigits(n) {
  return Math.round(n).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ",");
}

/** "Rs 4,500,000" (matches Fmt.price in the app). */
function formatPrice(price, currency = "LKR") {
  const p = num(price);
  if (p === null || p <= 0) return "Price on request";
  const symbol = !currency || currency === "LKR" ? "Rs" : currency;
  return `${symbol} ${groupDigits(p)}`;
}

/** "Rs 4.5M" style, for the price per perch. */
function formatPriceShort(value, currency = "LKR") {
  const symbol = !currency || currency === "LKR" ? "Rs" : currency;
  const trim = (v) => {
    const s = v.toFixed(v >= 100 ? 0 : v >= 10 ? 1 : 2);
    return s.includes(".") ? s.replace(/\.?0+$/, "") : s;
  };
  if (value >= 1e9) return `${symbol} ${trim(value / 1e9)}B`;
  if (value >= 1e6) return `${symbol} ${trim(value / 1e6)}M`;
  if (value >= 1e3) return `${symbol} ${trim(value / 1e3)}K`;
  return `${symbol} ${Math.round(value)}`;
}

/** "20 perches", "1.5 acres", "1,150 sq ft" (matches Fmt.size). */
function formatSize(size, unit) {
  const s = num(size);
  if (s === null || s <= 0) return "";
  const labels = SIZE_LABELS[unit] || SIZE_LABELS.perches;
  const rounded = Math.round(s * 100) / 100;
  const [whole, frac] = rounded.toString().split(".");
  const number = groupDigits(Number(whole)) + (frac ? `.${frac}` : "");
  return `${number} ${rounded === 1 ? labels[0] : labels[1]}`;
}

function pricePerPerch(price, size, unit, currency) {
  const p = num(price);
  const s = num(size);
  if (p === null || p <= 0 || s === null || s <= 0 || unit === "sqft") return "";
  const perches = s * (PERCHES_PER_UNIT[unit] || 1);
  return perches > 0 ? `${formatPriceShort(p / perches, currency)} / perch` : "";
}

/**
 * The text and image a link card shows for one listing document
 * (field names as stored in Firestore: name, price, landSize, ...).
 */
function listingCard(id, d) {
  const title = str(d.name) || "Property for sale";
  const category = str(d.category) || "Land";
  const currency = str(d.currency) || "LKR";
  const unit = str(d.landSizeUnit) || "perches";
  const period = {month: " / month", year: " / year"}[d.pricePeriod] || "";
  const price = formatPrice(d.price, currency) + (num(d.price) > 0 ? period : "");
  const purpose = {rent: "For rent", lease: "For lease"}[d.purpose] || "";
  const size = formatSize(d.landSize, unit);
  const place = [str(d.location), str(d.district)].filter(Boolean).join(", ");
  const verified = d.verificationStatus === "verified";
  const sold = d.status === "sold";
  const features = Array.isArray(d.features) ?
    d.features.filter((f) => typeof f === "string" && f.trim()).map((f) => f.trim()) :
    [];
  const images = Array.isArray(d.imageUrls) ?
    d.imageUrls.filter((u) => typeof u === "string" && /^https?:\/\//.test(u)) :
    [];

  // "Rs 4,500,000 · Hill-view land near Kandy town"
  const cardTitle = `${sold ? "SOLD · " : ""}${price} · ${title}`;

  // "Land · 20 perches · Gurudeniya, Kandy · ✓ Verified · Negotiable ·
  //  Clear deed, Electricity, Motorable road"
  const facts = [
    purpose ? `${category} ${purpose.toLowerCase()}` : category,
    size,
    place,
    verified ? "✓ Verified" : "",
    d.priceNegotiable === true && !sold ? "Negotiable" : "",
  ].filter(Boolean);
  let description = facts.join(" · ");
  if (features.length) description += ` · ${features.slice(0, 4).join(", ")}`;
  const about = str(d.description).replace(/\s+/g, " ");
  if (about) description += `. ${about}`;

  return {
    id,
    title,
    cardTitle,
    description: truncate(description, 300),
    price,
    pricePerPerch: pricePerPerch(d.price, d.landSize, unit, currency),
    category,
    purpose,
    size,
    place,
    verified,
    sold,
    negotiable: d.priceNegotiable === true,
    features,
    about,
    image: images[0] || "",
    images,
  };
}

function truncate(text, max) {
  if (text.length <= max) return text;
  const cut = text.slice(0, max - 1);
  const space = cut.lastIndexOf(" ");
  return `${(space > max * 0.6 ? cut.slice(0, space) : cut).replace(/[\s.,;·]+$/, "")}…`;
}

function esc(value) {
  return String(value)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
}

const STYLE = `
:root{--brand:#1471D3;--price:#0B7A43;--text:#1B1F24;--muted:#5B6470;--bg:#F6F8FB;--card:#fff;--line:#E3E7ED}
@media (prefers-color-scheme:dark){:root{--price:#5BD68F;--text:#ECEFF3;--muted:#A5ADB8;--bg:#121418;--card:#1C1F25;--line:#2C313A}}
*{box-sizing:border-box}body{margin:0;font-family:Poppins,system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;background:var(--bg);color:var(--text)}
main{max-width:560px;margin:0 auto;padding:0 0 32px}
.hero{position:relative;aspect-ratio:16/10;background:#dfe5ec;overflow:hidden}
.hero img{width:100%;height:100%;object-fit:cover;display:block}
.tag{position:absolute;top:14px;left:14px;padding:4px 12px;border-radius:999px;background:rgba(0,0,0,.55);color:#fff;font-size:13px;font-weight:600}
.body{padding:20px}
.pills{display:flex;gap:8px;flex-wrap:wrap;margin-bottom:12px}
.pill{padding:3px 12px;border-radius:999px;font-size:13px;font-weight:600;background:rgba(20,113,211,.12);color:var(--brand)}
.pill.ok{background:#1E9E5A;color:#fff}.pill.sold{background:#546E7A;color:#fff}.pill.warn{background:rgba(224,138,0,.14);color:#B86E00}
.price{font-size:30px;font-weight:700;color:var(--price);margin:0}
.ppp{color:var(--muted);font-size:14px;margin:2px 0 10px}
h1{font-size:22px;margin:0 0 6px;line-height:1.3}
.place{color:var(--muted);margin:0 0 18px}
.facts{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;background:var(--card);border:1px solid var(--line);border-radius:16px;padding:14px;text-align:center;margin-bottom:18px}
.facts b{display:block;font-size:15px}.facts span{font-size:12px;color:var(--muted)}
.features{display:flex;flex-wrap:wrap;gap:8px;margin:0 0 18px;padding:0;list-style:none}
.features li{border:1px solid var(--line);border-radius:12px;padding:6px 12px;font-size:14px;background:var(--card)}
.about{line-height:1.6;color:var(--text);white-space:pre-line;margin:0 0 22px}
.btn{display:block;text-align:center;text-decoration:none;font-weight:600;border-radius:12px;padding:14px;margin-bottom:10px}
.primary{background:var(--brand);color:#fff}.secondary{border:1px solid var(--line);color:var(--brand);background:var(--card)}
.foot{color:var(--muted);font-size:12px;text-align:center;margin-top:16px}
`;

/**
 * Full HTML page for a listing. [pageUrl] is the canonical share URL,
 * [appUrl] the deep link that opens the app, [storeUrl] where to get it.
 */
function renderListingPage(card, {pageUrl, appUrl, storeUrl, siteName = "Easy Idama"}) {
  const meta = [
    ["og:type", "website"],
    ["og:site_name", siteName],
    ["og:url", pageUrl],
    ["og:title", card.cardTitle],
    ["og:description", card.description],
    ...(card.image ? [
      ["og:image", card.image],
      ["og:image:alt", card.title],
    ] : []),
  ].map(([p, c]) => `<meta property="${p}" content="${esc(c)}">`);
  const twitter = [
    ["twitter:card", card.image ? "summary_large_image" : "summary"],
    ["twitter:title", card.cardTitle],
    ["twitter:description", card.description],
    ...(card.image ? [["twitter:image", card.image]] : []),
  ].map(([n, c]) => `<meta name="${n}" content="${esc(c)}">`);

  const pills = [
    `<span class="pill">${esc(card.category)}</span>`,
    card.verified ? `<span class="pill ok">✓ Verified</span>` : "",
    card.sold ? `<span class="pill sold">Sold</span>` : "",
    card.negotiable && !card.sold ? `<span class="pill warn">Negotiable</span>` : "",
  ].join("");
  const facts = [
    [card.size || "—", "Size"],
    [card.category, "Type"],
    [card.verified ? "Verified" : "Not yet", "Documents"],
  ].map(([v, l]) => `<div><b>${esc(v)}</b><span>${esc(l)}</span></div>`).join("");
  const features = card.features.length ?
    `<ul class="features">${card.features.map((f) => `<li>✓ ${esc(f)}</li>`).join("")}</ul>` :
    "";

  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${esc(card.cardTitle)} | ${esc(siteName)}</title>
<meta name="description" content="${esc(card.description)}">
<link rel="canonical" href="${esc(pageUrl)}">
${meta.join("\n")}
${twitter.join("\n")}
<meta name="theme-color" content="#1471D3">
<style>${STYLE}</style>
</head>
<body>
<main>
  <div class="hero">
    ${card.image ? `<img src="${esc(card.image)}" alt="${esc(card.title)}">` : ""}
    <span class="tag">${esc(card.category)}</span>
  </div>
  <div class="body">
    <div class="pills">${pills}</div>
    <p class="price">${esc(card.price)}</p>
    ${card.pricePerPerch ? `<p class="ppp">${esc(card.pricePerPerch)}</p>` : ""}
    <h1>${esc(card.title)}</h1>
    ${card.place ? `<p class="place">📍 ${esc(card.place)}</p>` : ""}
    <div class="facts">${facts}</div>
    ${features}
    ${card.about ? `<p class="about">${esc(card.about)}</p>` : ""}
    <a class="btn primary" href="${esc(appUrl)}">Open in Easy Idama</a>
    <a class="btn secondary" href="${esc(storeUrl)}">Get the app</a>
    <p class="foot">Shared from ${esc(siteName)}, Sri Lanka's land and property marketplace.</p>
  </div>
</main>
</body>
</html>`;
}

/** Shown for missing, pending or rejected listings. */
function renderNotFoundPage({homeUrl, storeUrl, siteName = "Easy Idama"}) {
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex">
<title>Listing not available | ${esc(siteName)}</title>
<meta property="og:title" content="${esc(siteName)}">
<meta property="og:description" content="Find, buy and sell land in Sri Lanka.">
<style>${STYLE}</style>
</head>
<body>
<main><div class="body">
  <h1>This listing isn't available</h1>
  <p class="place">It may have been removed, or it is still being reviewed.</p>
  <a class="btn primary" href="${esc(storeUrl)}">Browse property on ${esc(siteName)}</a>
  <a class="btn secondary" href="${esc(homeUrl)}">Home</a>
</div></main>
</body>
</html>`;
}

/** The listing id from a request path such as "/l/abc123" or "/l/abc123/". */
function listingIdFromPath(path) {
  const m = /^\/l\/([A-Za-z0-9_-]{1,128})\/?$/.exec(path || "");
  return m ? m[1] : null;
}

const BROWSE_STYLE = `
main.wide{max-width:960px;padding:20px}
.nav{display:flex;gap:8px;flex-wrap:wrap;margin:0 0 18px}
.nav a{padding:5px 12px;border-radius:999px;border:1px solid var(--line);background:var(--card);color:var(--text);text-decoration:none;font-size:14px}
.nav a.on{background:var(--brand);color:#fff;border-color:var(--brand)}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:16px}
.card{display:block;background:var(--card);border:1px solid var(--line);border-radius:16px;overflow:hidden;text-decoration:none;color:var(--text)}
.card img{width:100%;aspect-ratio:16/10;object-fit:cover;display:block;background:#dfe5ec}
.card div{padding:12px 14px}.card b{color:var(--price);font-size:17px}.card p{margin:4px 0 0;font-size:14px}.card small{color:var(--muted)}
`;

/**
 * A browse page (/browse/kandy/land) listing live properties as cards, with
 * links to other districts and types so search engines can crawl them all.
 */
function renderBrowsePage({heading, intro, cards, navLinks, pageUrl, storeUrl, siteName = "Easy Idama"}) {
  const items = cards.map((c) => `<a class="card" href="/l/${esc(c.id)}">
${c.image ? `<img src="${esc(c.image)}" alt="${esc(c.title)}" loading="lazy">` : ""}
<div><b>${esc(c.price)}</b><p>${esc(c.title)}</p><small>${esc([c.purpose, c.size, c.place].filter(Boolean).join(" · "))}</small></div></a>`).join("\n");
  const nav = navLinks.map((l) => `<a href="${esc(l.href)}"${l.on ? " class=\"on\"" : ""}>${esc(l.label)}</a>`).join("");
  const title = `${heading} | ${siteName}`;
  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${esc(title)}</title><meta name="description" content="${esc(intro)}">
<link rel="canonical" href="${esc(pageUrl)}">
<meta property="og:title" content="${esc(title)}"><meta property="og:description" content="${esc(intro)}">
<meta property="og:url" content="${esc(pageUrl)}"><meta property="og:site_name" content="${esc(siteName)}">
<style>${STYLE}${BROWSE_STYLE}</style></head>
<body><main class="wide"><h1>${esc(heading)}</h1><p class="place">${esc(intro)}</p>
<nav class="nav">${nav}</nav>
${cards.length ? `<section class="grid">${items}</section>` : "<p>No live listings here yet. Check back soon.</p>"}
<p style="margin-top:24px"><a class="btn primary" href="${esc(storeUrl)}">Get the ${esc(siteName)} app</a></p>
<p class="foot">${esc(siteName)} · Property in Sri Lanka</p></main></body></html>`;
}

module.exports = {
  renderBrowsePage,
  PUBLIC_STATUSES,
  formatPrice,
  formatSize,
  listingCard,
  renderListingPage,
  renderNotFoundPage,
  listingIdFromPath,
  esc,
};
