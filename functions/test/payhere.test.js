"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const {
  formatAmount,
  md5Upper,
  notifySignature,
  verifyNotification,
  amountsMatch,
} = require("../src/payhere");

const creds = {merchantId: "1211149", merchantSecret: "app-secret-xyz"};

function signedBody(overrides = {}) {
  const body = {
    merchant_id: "1211149",
    order_id: "VER-abc123",
    payment_id: "320025071278",
    payhere_amount: "2500.00",
    payhere_currency: "LKR",
    status_code: "2",
    ...overrides,
  };
  body.md5sig = notifySignature({
    merchantId: body.merchant_id,
    orderId: body.order_id,
    amount: body.payhere_amount,
    currency: body.payhere_currency,
    statusCode: body.status_code,
    merchantSecret: creds.merchantSecret,
  });
  return body;
}

test("md5Upper matches Node's md5 in upper case", () => {
  const expected = crypto.createHash("md5").update("hello").digest("hex").toUpperCase();
  assert.equal(md5Upper("hello"), expected);
});

test("signature follows the PayHere formula", () => {
  const inner = md5Upper(creds.merchantSecret);
  const expected = md5Upper(`1211149VER-abc1232500.00LKR2${inner}`);
  assert.equal(signedBody().md5sig, expected);
});

test("formatAmount always uses two decimals with no separators", () => {
  assert.equal(formatAmount(2500), "2500.00");
  assert.equal(formatAmount("1999.5"), "1999.50");
  assert.equal(formatAmount(1234567.891), "1234567.89");
  assert.throws(() => formatAmount(0));
  assert.throws(() => formatAmount("abc"));
});

test("a correctly signed success notification is accepted as paid", () => {
  const result = verifyNotification(signedBody(), creds);
  assert.deepEqual(result, {ok: true, status: "paid"});
});

test("status codes map to payment states", () => {
  assert.equal(verifyNotification(signedBody({status_code: "0"}), creds).status, "pending");
  assert.equal(verifyNotification(signedBody({status_code: "-1"}), creds).status, "cancelled");
  assert.equal(verifyNotification(signedBody({status_code: "-2"}), creds).status, "failed");
  assert.equal(verifyNotification(signedBody({status_code: "-3"}), creds).status, "chargedback");
});

test("lower-case signatures are still accepted", () => {
  const body = signedBody();
  body.md5sig = body.md5sig.toLowerCase();
  assert.equal(verifyNotification(body, creds).ok, true);
});

test("tampering with the amount invalidates the signature", () => {
  const body = signedBody();
  body.payhere_amount = "1.00";
  assert.deepEqual(verifyNotification(body, creds), {ok: false, reason: "bad signature"});
});

test("tampering with the status invalidates the signature", () => {
  const body = signedBody({status_code: "-2"});
  body.status_code = "2";
  assert.equal(verifyNotification(body, creds).ok, false);
});

test("a signature made with a different secret is rejected", () => {
  const body = signedBody();
  assert.equal(verifyNotification(body, {...creds, merchantSecret: "other"}).ok, false);
});

test("a different merchant id is rejected", () => {
  const result = verifyNotification(signedBody({merchant_id: "999"}), creds);
  assert.deepEqual(result, {ok: false, reason: "merchant mismatch"});
});

test("missing fields are rejected", () => {
  const body = signedBody();
  delete body.md5sig;
  assert.deepEqual(verifyNotification(body, creds), {ok: false, reason: "missing md5sig"});
  assert.equal(verifyNotification(null, creds).ok, false);
});

test("amountsMatch compares to the cent", () => {
  assert.equal(amountsMatch(2500, "2500.00"), true);
  assert.equal(amountsMatch("2500.00", "2500"), true);
  assert.equal(amountsMatch(2500, "2499.99"), false);
  assert.equal(amountsMatch(2500, "abc"), false);
});
