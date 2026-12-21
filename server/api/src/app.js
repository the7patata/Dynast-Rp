import express from "express";
import rateLimit from "express-rate-limit";
import helmet from "helmet";
import { pool } from "./db.js";
import {
  createSessionToken, hashPassword, hashSessionToken,
  safeSecretEqual, validCharacterName, validEmail, validPassword,
  verifyPassword
} from "./security.js";

const app = express();
app.disable("x-powered-by");
app.use(helmet());
app.use(express.json({ limit: "16kb", strict: true }));

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 10,
  standardHeaders: "draft-7",
  legacyHeaders: false,
  message: { error: { code: "RATE_LIMITED", message: "Muitas tentativas. Aguarde e tente novamente." } }
});

function publicError(res, status, code, message) {
  return res.status(status).json({ error: { code, message } });
}

function serviceAuthorized(req) {
  return safeSecretEqual(req.get("x-dynast-service-key"), process.env.DYNAST_SERVICE_KEY);
}

async function playerSession(req, res, next) {
  const header = req.get("authorization") || "";
  const match = /^Bearer ([A-Za-z0-9_-]{40,60})$/.exec(header);
  if (!match) return publicError(res, 401, "UNAUTHENTICATED", "Sessão inválida.");

  try {
    const tokenHash = hashSessionToken(match[1]);
    const result = await pool.query(
      `SELECT s.id AS session_id, s.account_id, s.character_id,
              a.status, a.admin_level,
              c.character_name, c.gender, c.model_key
         FROM player_sessions s
         JOIN accounts a ON a.id = s.account_id
         JOIN characters c ON c.id = s.character_id
        WHERE s.token_hash = $1
          AND s.revoked_at IS NULL
          AND s.expires_at > now()
        LIMIT 1`,
      [tokenHash]
    );
    const row = result.rows[0];
    if (!row || row.status !== "active") {
      return publicError(res, 401, "SESSION_INVALID", "Sessão inválida ou expirada.");
    }
    req.player = row;
    req.tokenHash = tokenHash;
    next();
  } catch (error) {
    next(error);
  }
}

app.get("/health", async (_req, res, next) => {
  try {
    await pool.query("SELECT 1");
    res.json({ status: "ok", service: "dynast-api" });
  } catch (error) {
    next(error);
  }
});

app.post("/v1/auth/register", authLimiter, async (req, res, next) => {
  const { email, password, characterName, gender } = req.body ?? {};
  if (!validEmail(email) || !validPassword(password) ||
      !validCharacterName(characterName) || !["male", "female"].includes(gender)) {
    return publicError(res, 400, "INVALID_INPUT", "Confira e-mail, senha, nome e gênero.");
  }

  const normalizedEmail = email.trim().toLowerCase();
  const normalizedName = characterName.trim();
  const modelKey = gender === "male" ? "dynast_male_base" : "dynast_female_base";

  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    const passwordHash = await hashPassword(password);
    const account = await client.query(
      "INSERT INTO accounts (email, password_hash) VALUES ($1, $2) RETURNING id",
      [normalizedEmail, passwordHash]
    );
    const character = await client.query(
      `INSERT INTO characters (account_id, character_name, gender, model_key)
       VALUES ($1, $2, $3, $4)
       RETURNING id, character_name, gender, model_key`,
      [account.rows[0].id, normalizedName, gender, modelKey]
    );
    await client.query("COMMIT");
    return res.status(201).json({
      accountId: account.rows[0].id,
      character: {
        characterId: character.rows[0].id,
        characterName: character.rows[0].character_name,
        gender: character.rows[0].gender,
        modelKey: character.rows[0].model_key
      }
    });
  } catch (error) {
    await client.query("ROLLBACK");
    if (error.code === "23505") {
      return publicError(res, 409, "ACCOUNT_OR_NAME_UNAVAILABLE", "E-mail ou nome indisponível.");
    }
    if (error.code === "23514") {
      return publicError(res, 400, "INVALID_INPUT", "Os dados enviados não atendem às regras.");
    }
    return next(error);
  } finally {
    client.release();
  }
});

app.post("/v1/auth/login", authLimiter, async (req, res, next) => {
  const { email, password } = req.body ?? {};
  if (!validEmail(email) || typeof password !== "string" || password.length > 128) {
    return publicError(res, 401, "INVALID_CREDENTIALS", "Não foi possível entrar com esses dados.");
  }

  try {
    const result = await pool.query(
      `SELECT a.id AS account_id, a.password_hash, a.status,
              c.id AS character_id, c.character_name, c.gender, c.model_key
         FROM accounts a
         JOIN characters c ON c.account_id = a.id AND c.is_active = TRUE
        WHERE lower(a.email) = lower($1)
        ORDER BY c.created_at ASC
        LIMIT 1`,
      [email.trim()]
    );
    const row = result.rows[0];
    // Run an Argon2id operation even when the account does not exist, reducing
    // the timing difference between unknown-email and wrong-password responses.
    const verified = row
      ? await verifyPassword(row.password_hash, password)
      : (await hashPassword(password), false);
    if (!row || !verified || row.status !== "active") {
      return publicError(res, 401, "INVALID_CREDENTIALS", "Não foi possível entrar com esses dados.");
    }

    const token = createSessionToken();
    const ttlHours = Math.min(Math.max(Number(process.env.SESSION_TTL_HOURS || 24), 1), 168);
    const expires = await pool.query(
      `INSERT INTO player_sessions (account_id, character_id, token_hash, expires_at)
       VALUES ($1, $2, $3, now() + ($4::text || ' hours')::interval)
       RETURNING expires_at`,
      [row.account_id, row.character_id, hashSessionToken(token), ttlHours]
    );
    return res.json({
      session: { accessToken: token, expiresAt: expires.rows[0].expires_at },
      character: {
        characterId: row.character_id,
        characterName: row.character_name,
        gender: row.gender,
        modelKey: row.model_key
      }
    });
  } catch (error) {
    next(error);
  }
});

app.post("/v1/auth/logout", playerSession, async (req, res, next) => {
  try {
    await pool.query(
      "UPDATE player_sessions SET revoked_at = now() WHERE token_hash = $1 AND revoked_at IS NULL",
      [req.tokenHash]
    );
    return res.status(204).end();
  } catch (error) {
    next(error);
  }
});

app.get("/v1/auth/session", playerSession, (req, res) => {
  res.json({
    valid: true,
    character: {
      characterId: req.player.character_id,
      characterName: req.player.character_name,
      gender: req.player.gender,
      modelKey: req.player.model_key
    }
  });
});

app.post("/v1/internal/sessions/validate", async (req, res) => {
  if (!serviceAuthorized(req)) {
    return publicError(res, 401, "SERVICE_UNAUTHORIZED", "Serviço não autorizado.");
  }
  const { accessToken } = req.body ?? {};
  if (typeof accessToken !== "string" || accessToken.length < 40 || accessToken.length > 60) {
    return publicError(res, 400, "INVALID_INPUT", "Token inválido.");
  }
  try {
    const result = await pool.query(
      `SELECT a.id AS account_id, a.admin_level, a.status,
              c.id AS character_id, c.character_name, c.gender, c.model_key
         FROM player_sessions s
         JOIN accounts a ON a.id = s.account_id
         JOIN characters c ON c.id = s.character_id
        WHERE s.token_hash = $1
          AND s.revoked_at IS NULL
          AND s.expires_at > now()
        LIMIT 1`,
      [hashSessionToken(accessToken)]
    );
    const row = result.rows[0];
    if (!row || row.status !== "active") {
      return res.status(401).json({ valid: false });
    }
    return res.json({
      valid: true,
      accountId: row.account_id,
      character: {
        characterId: row.character_id,
        characterName: row.character_name,
        gender: row.gender,
        modelKey: row.model_key
      },
      permissions: { adminLevel: row.admin_level, banned: false }
    });
  } catch (error) {
    console.error("internal session validation failed");
    return publicError(res, 500, "INTERNAL_ERROR", "Falha interna.");
  }
});

app.use((error, _req, res, _next) => {
  // Never print request bodies, passwords, tokens, or database credentials.
  console.error("request failed:", error?.code || "UNKNOWN_ERROR");
  return publicError(res, 500, "INTERNAL_ERROR", "Falha interna.");
});

export default app;
