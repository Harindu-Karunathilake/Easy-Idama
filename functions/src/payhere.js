"use strict";

// Pure helpers for the PayHere checkout notification (no Firebase imports, so
// they are unit-testable). Reference: PayHere "Checkout API -> Listening to
// payment notification". The md5sig PayHere sends is:
//   UPPER(MD5(merchant_id + order_id + payhere_amount + payhere_currency +
//             status_code + UPPER(MD5(merchant_secret))))

const crypto = require("node:crypto");

const STATUS_BY_CODE = Object.freeze({
  "2": "paid",
  "0": "pending",
  "-1": "cancelled",
  "-2": "failed",
  "-3": "chargedback",
});

function md5Upper(value) {
  return crypto.createHash("md5").update(String(value), "utf8").digest("hex").toUpperCase();
}

/** PayHere amounts always carry two decimals and no thousands separator. */
function formatAmount(amount) {
  const n = Number(amount);
  if (!Number.isFinite(n) || n <= 0) {
    throw new Error(`Invalid amount: ${amount}`);
  }
  return n.toFixed(2);
}

function notifySignature({merchantId, orderId, amount, currency, statusCode, merchantSecret}) {
  return md5Upper(
    `${merchantId}${orderId}${amount}${currency}${statusCode}${md5Upper(merchantSecret)}`,
  );
}

function safeEqual(a, b) {
  const left = Buffer.from(String(a).toUpperCase());
  const right = Buffer.from(String(b).toUpperCase());
  return left.length === right.length && crypto.timingSafeEqual(left, right);
}

/**
 * Checks a notification body against our merchant credentials.
 * Returns {ok: true, status} or {ok: false, reason}.
 */
function verifyNotification(body, {merchantId, merchantSecret}) {
  if (!body || typeof body !== "object") {
    return {ok: false, reason: "empty body"};
  }
  const required = [
    "merchant_id", "order_id", "payhere_amount", "payhere_currency", "status_code", "md5sig",
  ];
  for (const key of required) {
    if (body[key] === undefined || body[key] === null || String(body[key]) === "") {
      return {ok: false, reason: `missing ${key}`};
    }
  }
  if (String(body.merchant_id) !== String(merchantId)) {
    return {ok: false, reason: "merchant mismatch"};
  }
  const expected = notifySignature({
    merchantId: body.merchant_id,
    orderId: body.order_id,
    amount: body.payhere_amount,
    currency: body.payhere_currency,
    statusCode: body.status_code,
    merchantSecret,
  });
  if (!safeEqual(expected, body.md5sig)) {
    return {ok: false, reason: "bad signature"};
  }
  const status = STATUS_BY_CODE[String(body.status_code)] || "unknown";
  return {ok: true, status};
}

function amountsMatch(expected, received) {
  const a = Number(expected);
  const b = Number(received);
  return Number.isFinite(a) && Number.isFinite(b) && a.toFixed(2) === b.toFixed(2);
}

module.exports = {
  STATUS_BY_CODE,
  md5Upper,
  formatAmount,
  notifySignature,
  verifyNotification,
  amountsMatch,
};
