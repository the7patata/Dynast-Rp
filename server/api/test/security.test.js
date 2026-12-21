import test from "node:test";
import assert from "node:assert/strict";
import {
  createSessionToken, hashSessionToken, safeSecretEqual,
  validEmail, validPassword, validCharacterName
} from "../src/security.js";

test("session tokens are random opaque values and hash deterministically", () => {
  const a = createSessionToken();
  const b = createSessionToken();
  assert.notEqual(a, b);
  assert.ok(a.length >= 40 && a.length <= 60);
  assert.deepEqual(hashSessionToken(a), hashSessionToken(a));
  assert.notDeepEqual(hashSessionToken(a), hashSessionToken(b));
});

test("service secret comparison rejects mismatches", () => {
  assert.equal(safeSecretEqual("abc123", "abc123"), true);
  assert.equal(safeSecretEqual("abc123", "abc124"), false);
  assert.equal(safeSecretEqual(undefined, "abc123"), false);
});

test("email, password and character name validators enforce boundaries", () => {
  assert.equal(validEmail("rp@example.com"), true);
  assert.equal(validEmail("bad-email"), false);
  assert.equal(validPassword("senha-segura-123"), true);
  assert.equal(validPassword("123"), false);
  assert.equal(validCharacterName("João Silva"), true);
  assert.equal(validCharacterName("x"), false);
  assert.equal(validCharacterName("nome<script>"), false);
});
