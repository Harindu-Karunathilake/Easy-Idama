#!/usr/bin/env node
/*
 * Fills the LOCAL Firebase emulators with sample data: users, listings with
 * photos, a chat and notifications. It refuses to run unless every emulator
 * host is set, so it can never write to the live project.
 *
 *   npm --prefix functions ci            # once, installs firebase-admin
 *   firebase emulators:start             # in another terminal
 *   node tool/seed/seed.js
 *   flutter run --dart-define=USE_EMULATORS=true
 *
 * Demo sign-in (emulator only): amaya@example.com / demo-password
 *
 * Photos: tool/seed/photos (Unsplash License, see CREDITS.md).
 */
'use strict';

const path = require('path');
const fs = require('fs');
const { createRequire } = require('module');

const PROJECT_ID = process.env.GCLOUD_PROJECT || 'easy-idama-1234';
const BUCKET = process.env.STORAGE_BUCKET || `${PROJECT_ID}.firebasestorage.app`;
// Host the app uses to reach the emulators (Android emulator = 10.0.2.2).
const APP_HOST = process.env.EMULATOR_HOST || '10.0.2.2';

process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= '127.0.0.1:9099';
process.env.FIREBASE_STORAGE_EMULATOR_HOST ||= '127.0.0.1:9199';
for (const key of ['FIRESTORE_EMULATOR_HOST', 'FIREBASE_AUTH_EMULATOR_HOST', 'FIREBASE_STORAGE_EMULATOR_HOST']) {
  const host = process.env[key];
  if (!/^(127\.0\.0\.1|localhost|\[::1\]):\d+$/.test(host)) {
    console.error(`${key}=${host} is not a local emulator. Refusing to seed.`);
    process.exit(1);
  }
}

// firebase-admin is installed for Cloud Functions; reuse it.
const requireFromFunctions = createRequire(path.join(__dirname, '../../functions/package.json'));
const { initializeApp } = requireFromFunctions('firebase-admin/app');
const { getFirestore, GeoPoint, Timestamp } = requireFromFunctions('firebase-admin/firestore');
const { getAuth } = requireFromFunctions('firebase-admin/auth');
const { getStorage } = requireFromFunctions('firebase-admin/storage');
initializeApp({ projectId: PROJECT_ID, storageBucket: BUCKET });
const db = getFirestore();
const auth = getAuth();

const PASSWORD = 'demo-password';
const users = {
  amaya: { uid: 'demo-amaya', name: 'Amaya Jayasinghe', email: 'amaya@example.com', phone: '+94771234567' },
  kasun: {
    uid: 'demo-kasun', name: 'Kasun Perera', email: 'kasun@example.com', phone: '+94712345678',
    extra: { isAgent: true, agencyName: 'Hill Country Properties', bio: 'Helping families find land around Kandy since 2012.' },
    stats: { ratingCount: 1, ratingAverage: 5, replyCount: 4, replyMinutesTotal: 140 },
  },
  dilani: { uid: 'demo-dilani', name: 'Dilani Fernando', email: 'dilani@example.com', phone: '+94761234567' },
  ruwan: { uid: 'demo-ruwan', name: 'Ruwan Silva', email: 'ruwan@example.com', phone: '+94701234567' },
};

const daysAgo = (d, h = 0) => Timestamp.fromDate(new Date(Date.now() - (d * 24 + h) * 3600 * 1000));

const listings = [
  {
    id: 'demo-kandy-hills', owner: 'kasun', photos: ['land-kandy-hills'], featured: true, verified: true, age: 1,
    name: 'Hill-view land near Kandy town', category: 'Land', price: 4500000, negotiable: true,
    size: 20, unit: 'perches', district: 'Kandy', location: 'Gurudeniya', geo: [7.2706, 80.6152],
    features: ['Clear deed', 'Mountain view', 'Electricity', 'Pipe-borne water', 'Motorable road'],
    description: 'A quiet 20-perch block on a gentle slope with views over the Hantana range, 10 minutes from Kandy town. Road access to the boundary, electricity and water available. Ideal for a family home.',
  },
  {
    id: 'demo-galle-villa', owner: 'dilani', photos: ['house-villa-galle-1', 'house-villa-galle-2'], featured: true, verified: true, age: 2,
    name: 'Four-bedroom villa with pool, Unawatuna', category: 'House', price: 68000000, negotiable: false,
    size: 32, unit: 'perches', district: 'Galle', location: 'Unawatuna', geo: [6.0174, 80.2489],
    features: ['Swimming pool', '4 bedrooms', 'Garden', 'Near beach', 'Parking for 3'],
    description: 'Modern villa 600 m from Unawatuna beach. Open-plan living area, four en-suite bedrooms, a 10 m pool and a landscaped garden. Sold fully furnished.',
  },
  {
    id: 'demo-colombo-apartment', owner: 'ruwan', photos: ['apartment-colombo-1', 'apartment-colombo-2'], featured: true, verified: false, age: 3,
    name: '2-bed apartment in Colombo 3', category: 'Apartment', price: 42500000, negotiable: true,
    size: 1150, unit: 'sqft', district: 'Colombo', location: 'Kollupitiya', geo: [6.9101, 79.8513],
    features: ['City view', 'Gym', '24h security', 'Lift', '1 parking slot'],
    description: 'Bright 14th-floor apartment a short walk from Galle Road. Two bedrooms, two bathrooms and a balcony facing the city. Building has a gym, rooftop pool and backup power.',
  },
  {
    id: 'demo-tea-land', owner: 'kasun', photos: ['land-tea-nuwara-eliya'], featured: false, verified: true, age: 4,
    name: 'Tea land with stream, Nuwara Eliya', category: 'Land', price: 18000000, negotiable: true,
    size: 2, unit: 'acres', district: 'Nuwara Eliya', location: 'Kandapola', geo: [6.9890, 80.8180],
    features: ['Tea cultivated', 'Stream boundary', 'Cool climate', 'Clear deed'],
    description: 'Two acres of producing tea with a stream along one boundary. Cool climate, 15 minutes from Nuwara Eliya town. Suitable for a holiday bungalow or continued cultivation.',
  },
  {
    id: 'demo-modern-house', owner: 'dilani', photos: ['house-modern-colombo'], featured: false, verified: false, age: 5,
    name: 'Modern 3-storey house, Battaramulla', category: 'House', price: 55000000, negotiable: true,
    size: 12, unit: 'perches', district: 'Colombo', location: 'Battaramulla', geo: [6.8990, 79.9180],
    features: ['3 bedrooms', 'Rooftop terrace', 'Solar panels', 'Close to schools'],
    description: 'Architect-designed house on a quiet lane, five minutes from the Parliament road. Three bedrooms, a rooftop terrace and solar power.',
  },
  {
    id: 'demo-paddy', owner: 'ruwan', photos: ['land-paddy-kurunegala'], featured: false, verified: false, age: 6,
    name: 'Paddy land with road frontage', category: 'Land', price: 3200000, negotiable: true,
    size: 1, unit: 'acres', district: 'Kurunegala', location: 'Wariyapola', geo: [7.6230, 80.2450],
    features: ['Road frontage', 'Irrigation', 'Flat land'],
    description: 'One acre of irrigated paddy land with 60 m of frontage on a carpeted road. Two harvests a year.',
  },
  {
    id: 'demo-beach-land', owner: 'kasun', photos: ['land-beach-galle'], featured: false, verified: true, age: 7,
    name: 'Beachfront land, Hikkaduwa', category: 'Land', price: 36000000, negotiable: false,
    size: 40, unit: 'perches', district: 'Galle', location: 'Hikkaduwa', geo: [6.1395, 80.1010],
    features: ['Beach access', 'Tourist zone', 'Clear deed', 'Electricity'],
    description: 'Rare 40-perch beachfront block in the Hikkaduwa tourist zone. Direct beach access, suitable for a boutique hotel or villa.',
  },
  {
    id: 'demo-coconut', owner: 'dilani', photos: ['land-coconut-gampaha'], featured: false, verified: false, age: 8,
    name: 'Coconut land near Negombo', category: 'Land', price: 9500000, negotiable: true,
    size: 80, unit: 'perches', district: 'Gampaha', location: 'Divulapitiya', geo: [7.2250, 80.0150],
    features: ['Coconut trees', 'Well', 'Electricity'],
    description: 'Eighty perches of coconut land with a well and electricity, 25 minutes from the airport.',
  },
  {
    id: 'demo-negombo-house', owner: 'ruwan', photos: ['house-negombo'], featured: false, verified: false, age: 9,
    name: 'Family house near the lagoon', category: 'House', price: 29500000, negotiable: true,
    size: 15, unit: 'perches', district: 'Gampaha', location: 'Negombo', geo: [7.2008, 79.8737],
    features: ['4 bedrooms', 'Garden', 'Lagoon view'],
    description: 'Spacious two-storey house with a garden and lagoon views, close to Negombo town and schools.',
  },
  {
    id: 'demo-kandy-house', owner: 'amaya', photos: ['house-kandy'], featured: false, verified: true, age: 10,
    name: 'New house with garden, Peradeniya', category: 'House', price: 38000000, negotiable: true,
    size: 14, unit: 'perches', district: 'Kandy', location: 'Peradeniya', geo: [7.2690, 80.5950],
    features: ['3 bedrooms', 'Garden', 'Near university', 'Parking'],
    description: 'Newly built house near the Peradeniya university and botanical gardens. Three bedrooms, open kitchen and a mature garden.',
  },
  {
    id: 'demo-river-land', owner: 'amaya', photos: ['land-river-ratnapura'], featured: false, verified: false, age: 0, status: 'pending',
    name: 'Riverside land, Ratnapura', category: 'Land', price: 6800000, negotiable: true,
    size: 60, unit: 'perches', district: 'Ratnapura', location: 'Kuruwita', geo: [6.7770, 80.3650],
    features: ['River frontage', 'Flat land'],
    description: 'Sixty perches of flat land along the river, ideal for a weekend home.',
  },
  {
    id: 'demo-shop', owner: 'kasun', photos: ['commercial-kandy'], featured: false, verified: false, age: 11,
    name: 'Corner shop building, Kandy town', category: 'Commercial', price: 85000000, negotiable: true,
    size: 4200, unit: 'sqft', district: 'Kandy', location: 'Kandy town', geo: [7.2936, 80.6350],
    features: ['Main road', 'Two floors', 'Rented'],
    description: 'Two-floor commercial building on a busy corner, currently rented to two tenants.',
  },
  {
    id: 'demo-annex-rent', owner: 'dilani', photos: ['house-annex-nugegoda'], featured: false, verified: false, age: 2,
    purpose: 'rent', pricePeriod: 'month',
    name: 'Furnished annex for rent, Nugegoda', category: 'House', price: 85000, negotiable: false,
    size: 6, unit: 'perches', district: 'Colombo', location: 'Nugegoda', geo: [6.8649, 79.8997],
    features: ['Furnished', 'Separate entrance', 'Parking'],
    description: 'Two-room furnished annex with a separate entrance, 5 minutes from Nugegoda junction. Six months advance is not required; one month deposit.',
  },
  {
    id: 'demo-plot-block', owner: 'kasun', photos: ['land-plots-kundasale'], featured: false, verified: false, age: 4,
    name: 'Plots from a 60-perch block, Kundasale', category: 'Land', price: 3000000, negotiable: true,
    size: 60, unit: 'perches', district: 'Kandy', location: 'Kundasale', geo: [7.2797, 80.6838],
    features: ['Clear deed', 'Motorable road', 'Electricity'],
    plots: [
      { label: 'Lot 1', perches: 10, price: 3000000 },
      { label: 'Lot 2', perches: 10, price: 3200000 },
      { label: 'Lot 3', perches: 12, price: 3800000 },
      { label: 'Lot 4', perches: 15, price: 4500000 },
    ],
    soldPlots: ['Lot 1'],
    description: 'A 60-perch block divided into four lots with a 15-foot access road and an approved survey plan.',
  },
];

async function uploadPhoto(owner, listingId, name) {
  const file = path.join(__dirname, 'photos', `${name}.jpg`);
  const dest = `listings/${owner}/${listingId}/${name}.jpg`;
  await getStorage().bucket().upload(file, { destination: dest, contentType: 'image/jpeg' });
  return `http://${APP_HOST}:9199/v0/b/${BUCKET}/o/${encodeURIComponent(dest)}?alt=media`;
}

async function main() {
  for (const u of Object.values(users)) {
    await auth.deleteUser(u.uid).catch(() => {});
    await auth.createUser({
      uid: u.uid, email: u.email, password: PASSWORD, displayName: u.name, emailVerified: true,
    });
    await db.doc(`Users/${u.uid}`).set({
      name: u.name, email: u.email, phone: u.phone, role: 'user', status: 'active',
      notificationsEnabled: true, createdAt: daysAgo(40), ...u.extra,
    });
    // Normally copied by the onUserWritten function; seeded directly so the
    // demo works without the Functions emulator.
    await db.doc(`PublicProfiles/${u.uid}`).set({
      name: u.name, photoUrl: null, isAgent: false, agencyName: '', bio: '',
      joinedAt: daysAgo(40), ...u.extra, ...u.stats,
    });
  }

  await db.doc('config/public').set({
    verificationFee: 2500, verificationFeeLkr: 2500, minSupportedBuild: 0, boostPlans: { 7: 1500, 30: 4500 },
  });

  // Demo lawyers and surveyors (made-up names and numbers).
  const pros = [
    ['demo-pro-1', 'Example Law Chambers', 'lawyer', 'Kandy', 'Deeds, title searches and land transfers.'],
    ['demo-pro-2', 'Sample Notary Services', 'notary', 'Galle', 'Deed writing and registration.'],
    ['demo-pro-3', 'Demo Survey Associates', 'surveyor', 'Kandy', 'Boundary surveys and subdivision plans.'],
    ['demo-pro-4', 'Test Valuers', 'valuer', 'Colombo', 'Bank valuations for housing loans.'],
  ];
  for (const [id, name, type, district, about] of pros) {
    await db.doc(`professionals/${id}`).set({
      name, type, district, about, phone: '+94110000000', email: '', active: true, createdAt: daysAgo(10),
    });
  }

  for (const l of listings) {
    const owner = users[l.owner];
    const imageUrls = [];
    for (const p of l.photos) imageUrls.push(await uploadPhoto(owner.uid, l.id, p));
    await db.doc(`Listings/${l.id}`).set({
      name: l.name, description: l.description, category: l.category,
      price: l.price, currency: 'LKR', priceNegotiable: l.negotiable,
      landSize: l.size, landSizeUnit: l.unit, district: l.district, location: l.location,
      geo: new GeoPoint(l.geo[0], l.geo[1]), imageUrls, features: l.features,
      userId: owner.uid, ownerName: owner.name, ownerPhotoUrl: null, contactPhone: owner.phone,
      status: l.status || 'approved', verificationStatus: l.verified ? 'verified' : 'none',
      featured: l.featured, createdAt: daysAgo(l.age, 3), updatedAt: daysAgo(l.age, 3),
      purpose: l.purpose || 'sale', pricePeriod: l.pricePeriod || 'total',
      plots: l.plots || [], ...(l.soldPlots ? { soldPlots: l.soldPlots } : {}),
    });
    console.log(`listing ${l.id} (${imageUrls.length} photo${imageUrls.length === 1 ? '' : 's'})`);
  }

  // Amaya saved a couple of listings.
  for (const id of ['demo-galle-villa', 'demo-tea-land']) {
    await db.doc(`Users/${users.amaya.uid}/favorites/${id}`).set({ listingId: id, createdAt: daysAgo(1) });
  }

  // Amaya gets alerts for new land in Kandy.
  await db.doc(`Users/${users.amaya.uid}/savedSearches/demo-kandy-land`).set({
    name: 'Land in Kandy', alerts: true, filter: { category: 'Land', district: 'Kandy' }, createdAt: daysAgo(3),
  });

  // Views, saves and enquiries for the sellers' stats.
  for (const [id, i] of listings.map((l, i) => [l.id, i])) {
    await db.doc(`listingStats/${id}`).set({ views: 40 + i * 17, saves: 2 + (i % 4), enquiries: 1 + (i % 3) });
  }

  // A conversation between Amaya (buyer) and Kasun (seller).
  const a = users.amaya;
  const k = users.kasun;
  const chatId = [a.uid, k.uid].sort().join('_');
  const viewingAt = new Date(Date.now() + 3 * 24 * 3600 * 1000);
  viewingAt.setHours(10, 30, 0, 0);
  const messages = [
    [a, 'Hi Kasun, is the Gurudeniya land still available?', 26],
    [k, 'Yes, it is. Would you like to see it this week?', 25],
    [a, 'That would be great. Is the road motorable all the way?', 24],
    [k, 'Yes, carpeted up to the boundary. The deed is clear and I can share a copy.', 23],
    [a, 'Requested a viewing', 2, 'viewing_request'],
    [k, 'Saturday 10.30 works for me. See you there!', 1],
  ];
  const chatRef = db.doc(`chats/${chatId}`);
  await db.recursiveDelete(chatRef).catch(() => {});
  for (const [from, text, hoursAgo, type] of messages) {
    const to = from === a ? k : a;
    await chatRef.collection('messages').add({
      senderId: from.uid, receiverId: to.uid, text, type: type || 'text', listingId: 'demo-kandy-hills',
      timestamp: Timestamp.fromDate(new Date(Date.now() - hoursAgo * 3600 * 1000)),
      ...(type ? { viewingAt: Timestamp.fromDate(viewingAt) } : {}),
    });
  }
  await chatRef.set({
    participants: [a.uid, k.uid].sort(),
    participantInfo: { [a.uid]: { name: a.name, photoUrl: null }, [k.uid]: { name: k.name, photoUrl: null } },
    lastMessage: 'Saturday 10.30 works for me. See you there!',
    lastMessageAt: Timestamp.fromDate(new Date(Date.now() - 3600 * 1000)),
    lastSenderId: k.uid, listingId: 'demo-kandy-hills', listingTitle: 'Hill-view land near Kandy town',
    unread: { [a.uid]: 1, [k.uid]: 0 },
  });

  // Amaya chatted with Kasun, so she can rate him.
  await db.doc(`PublicProfiles/${k.uid}/reviews/${a.uid}`).set({
    reviewerId: a.uid, reviewerName: a.name, reviewerPhotoUrl: null, rating: 5,
    text: 'Quick to reply and the deed was exactly as described.', createdAt: daysAgo(1), updatedAt: daysAgo(1),
  });

  const notes = [
    ['price_drop', 'Price drop on a saved listing', 'Four-bedroom villa with pool, Unawatuna dropped to Rs 68,000,000.', 5, false, { listingId: 'demo-galle-villa' }],
    ['chat', 'New message from Kasun Perera', 'Saturday 10.30 works for me. See you there!', 1, false, {}],
    ['verification_approved', 'Your listing is verified', 'New house with garden, Peradeniya now shows the Verified badge.', 20, false, { listingId: 'demo-kandy-house' }],
    ['listing_approved', 'Your listing is live', 'New house with garden, Peradeniya is now visible to buyers.', 230, true, { listingId: 'demo-kandy-house' }],
  ];
  for (const [type, title, body, hoursAgo, read, data] of notes) {
    await db.collection(`Users/${a.uid}/notifications`).add({
      type, title, body, read, data, createdAt: Timestamp.fromDate(new Date(Date.now() - hoursAgo * 3600 * 1000)),
    });
  }

  // Buyers looking for property.
  const wanted = [
    [users.ruwan, 'Land', 'Kandy', 'sale', 6000000, 15, 'Looking for a quiet block for a family home.', 1],
    [users.dilani, 'House', 'Galle', 'rent', 120000, null, 'Near the beach, from January.', 3],
    [users.amaya, 'Apartment', 'Colombo', 'sale', 40000000, null, '', 6],
  ];
  for (const [u, category, district, purpose, maxPrice, minPerches, note, age] of wanted) {
    await db.collection('wanted').add({
      userId: u.uid, userName: u.name, category, district, purpose, maxPrice, minPerches, note,
      status: 'open', notifiedSellers: 1, createdAt: daysAgo(age),
    });
  }

  // Map landmarks.
  const landmarks = [
    ['Kadawatha interchange', 'expressway', 7.0013, 79.9533],
    ['Kandy railway station', 'railway', 7.2903, 80.6326],
    ['Teaching Hospital Kandy', 'hospital', 7.2869, 80.6312],
    ['Galle interchange (Pinnaduwa)', 'expressway', 6.0711, 80.2511],
    ['Kottawa interchange', 'expressway', 6.8410, 79.9650],
  ];
  for (const [name, type, lat, lng] of landmarks) await db.collection('landmarks').add({ name, type, lat, lng });

  // Market trends (normally computed nightly by refreshTrends).
  const month = (back) => {
    const d = new Date();
    d.setUTCDate(1);
    d.setUTCMonth(d.getUTCMonth() - back);
    return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, '0')}`;
  };
  const series = (start, step) => Object.fromEntries(
    [5, 4, 3, 2, 1, 0].map((back, i) => [month(back), { median: Math.round(start * (1 + step * i)), count: 3 + i }]));
  await db.doc('stats/landTrends').set({
    districts: { Kandy: series(210000, 0.015), Galle: series(380000, 0.02), Colombo: series(1450000, 0.01) },
    listings: 42, updatedAt: Timestamp.now(),
  });

  console.log(`\nSeeded ${listings.length} listings. Sign in as ${a.email} / ${PASSWORD}`);
}

main().then(() => process.exit(0), (e) => {
  console.error(e);
  process.exit(1);
});
