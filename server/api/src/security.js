import crypto from "node:crypto";
import argon2 from "argon2";

export async function hashPassword(password) {
  return argon2.hash(password, {
    type: argon2.argon2id,
    memoryCost: 19456,
    timeCost: 2,
    parallelism: 1
  });
}

export async function verifyPassword(hash, password) {
  try {
    return await argon2.verify(hash, password);
  } catch {
    return false;
  }
}

export function createSessionToken() {
  return crypto.randomBytes(32).toString("base64url");
}

export function hashSessionToken(token) {
  return crypto.createHash("sha256").update(token, "utf8").digest();
}

export function safeSecretEqual(received, expected) {
  if (typeof received !== "string" || typeof expected !== "string") return false;
  const a = Buffer.from(received, "utf8");
  const b = Buffer.from(expected, "utf8");
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

export function validEmail(value) {
  return typeof value === "string" &&
    value.length <= 254 &&
    /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value.trim());
}

export function validPassword(value) {
  return typeof value === "string" &&
    value.length >= 10 &&
    value.length <= 128;
}

export function validCharacterName(value) {
  return typeof value === "string" &&
    value.trim().length >= 3 &&
    value.trim().length <= 24 &&
    /^[\p{L}\p{N} _.-]+$/u.test(value.trim());
}
