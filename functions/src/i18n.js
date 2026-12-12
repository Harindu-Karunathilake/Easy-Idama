/**
 * Push and in-app notification text in English, Sinhala and Tamil. The app
 * stores the user's language on Users/{uid}.language; anything else gets
 * English. Sinhala and Tamil need a native speaker's review before launch.
 */

const MESSAGES = {
  listing_approved: {
    en: ["Your listing is live", "{name} is now visible to buyers."],
    si: ["ඔබේ දැන්වීම දැන් සජීවීයි", "{name} දැන් ගැනුම්කරුවන්ට පෙනේ."],
    ta: ["உங்கள் விளம்பரம் வெளியிடப்பட்டது", "{name} இப்போது வாங்குபவர்களுக்குத் தெரியும்."],
  },
  listing_rejected: {
    en: ["Your listing needs changes", "{reason}"],
    si: ["ඔබේ දැන්වීමට වෙනස්කම් අවශ්‍යයි", "{reason}"],
    ta: ["உங்கள் விளம்பரத்தில் மாற்றங்கள் தேவை", "{reason}"],
  },
  verification_pending: {
    en: ["Payment received", "We're reviewing the documents for {name}."],
    si: ["ගෙවීම ලැබුණා", "{name} සඳහා ලේඛන අපි පරීක්ෂා කරමින් සිටිමු."],
    ta: ["கட்டணம் பெறப்பட்டது", "{name} க்கான ஆவணங்களை நாங்கள் சரிபார்க்கிறோம்."],
  },
  verification_approved: {
    en: ["Listing verified", "{name} now shows the verified badge."],
    si: ["දැන්වීම තහවුරු කළා", "{name} දැන් තහවුරු ලාංඡනය පෙන්වයි."],
    ta: ["விளம்பரம் சரிபார்க்கப்பட்டது", "{name} இப்போது சரிபார்ப்பு முத்திரையைக் காட்டுகிறது."],
  },
  verification_rejected: {
    en: ["Verification not approved", "{reason}"],
    si: ["තහවුරු කිරීම අනුමත නොවීය", "{reason}"],
    ta: ["சரிபார்ப்பு அங்கீகரிக்கப்படவில்லை", "{reason}"],
  },
  listing_boosted: {
    en: ["Your listing is boosted", "{name} is featured until {date}."],
    si: ["ඔබේ දැන්වීම ප්‍රවර්ධනය කළා", "{name} {date} දක්වා විශේෂාංගගත වේ."],
    ta: ["உங்கள் விளம்பரம் முன்னிலைப்படுத்தப்பட்டது", "{name} {date} வரை சிறப்பிக்கப்படும்."],
  },
  saved_search: {
    en: ["New match for {search}", "{name}{price}"],
    si: ["{search} සඳහා නව ගැළපීමක්", "{name}{price}"],
    ta: ["{search} க்கு புதிய பொருத்தம்", "{name}{price}"],
  },
  price_drop: {
    en: ["Price drop on a saved listing", "{name}: {from} → {to}"],
    si: ["සුරැකි දැන්වීමක මිල අඩු විය", "{name}: {from} → {to}"],
    ta: ["சேமித்த விளம்பரத்தின் விலை குறைந்தது", "{name}: {from} → {to}"],
  },
  wanted_match: {
    en: ["A buyer is looking for property like yours", "{wanted}"],
    si: ["ගැනුම්කරුවෙක් ඔබේ වැනි දේපළක් සොයයි", "{wanted}"],
    ta: ["ஒரு வாங்குபவர் உங்களுடையது போன்ற சொத்தைத் தேடுகிறார்", "{wanted}"],
  },
  credits_added: {
    en: ["Boost credits added", "{credits} credits are ready to use on your listings."],
    si: ["ප්‍රවර්ධන ණය එකතු කළා", "ඔබේ දැන්වීම් සඳහා ණය {credits}ක් භාවිතයට සූදානම්."],
    ta: ["முன்னிலைப்படுத்தல் கிரெடிட்கள் சேர்க்கப்பட்டன", "உங்கள் விளம்பரங்களுக்கு {credits} கிரெடிட்கள் தயாராக உள்ளன."],
  },
  deed_check_paid: {
    en: ["Document check booked", "We'll arrange the check for {name} and update you here."],
    si: ["ලේඛන පරීක්ෂාව වෙන් කළා", "{name} සඳහා පරීක්ෂාව අපි සංවිධානය කර මෙහි දැනුම් දෙන්නෙමු."],
    ta: ["ஆவணச் சரிபார்ப்பு பதிவு செய்யப்பட்டது", "{name} க்கான சரிபார்ப்பை ஏற்பாடு செய்து இங்கே தெரிவிப்போம்."],
  },
  deed_check_updated: {
    en: ["Document check update", "{name}: {status}"],
    si: ["ලේඛන පරීක්ෂාවේ යාවත්කාලීනය", "{name}: {status}"],
    ta: ["ஆவணச் சரிபார்ப்பு புதுப்பிப்பு", "{name}: {status}"],
  },
  agency_added: {
    en: ["You joined an agency team", "You're now part of {agency} on Easy Idama."],
    si: ["ඔබ ආයතන කණ්ඩායමකට එක් වුණා", "ඔබ දැන් Easy Idama හි {agency} හි කොටසකි."],
    ta: ["நீங்கள் ஒரு நிறுவனக் குழுவில் சேர்ந்தீர்கள்", "நீங்கள் இப்போது Easy Idama இல் {agency} இன் ஒரு பகுதி."],
  },
};

const LANGUAGES = ["en", "si", "ta"];

function fill(template, params) {
  return template.replace(/\{(\w+)\}/g, (_, k) => (params && params[k] != null ? String(params[k]) : ""));
}

/** {title, body} for a message key in the user's language (English fallback). */
function message(key, language, params = {}) {
  const entry = MESSAGES[key];
  if (!entry) throw new Error(`Unknown message ${key}`);
  const lang = LANGUAGES.includes(language) ? language : "en";
  const [title, body] = entry[lang] || entry.en;
  return {title: fill(title, params), body: fill(body, params)};
}

module.exports = {MESSAGES, LANGUAGES, message, fill};
