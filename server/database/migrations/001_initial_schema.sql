-- Dynast Rp — PostgreSQL schema v1
-- Proposed migration only. Apply only after selecting/creating the private database.
-- Never store plaintext passwords, access tokens, API keys, or host credentials.

BEGIN;

CREATE TABLE IF NOT EXISTS accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email TEXT NOT NULL,
    password_hash TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'disabled', 'banned', 'pending')),
    admin_level SMALLINT NOT NULL DEFAULT 0
        CHECK (admin_level BETWEEN 0 AND 5),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT accounts_email_nonempty CHECK (length(trim(email)) > 3)
);

CREATE UNIQUE INDEX IF NOT EXISTS accounts_email_lower_uq
    ON accounts (lower(email));

CREATE TABLE IF NOT EXISTS characters (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id UUID NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
    character_name TEXT NOT NULL,
    gender TEXT NOT NULL CHECK (gender IN ('male', 'female')),
    model_key TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT characters_name_length CHECK (
        length(trim(character_name)) BETWEEN 3 AND 24
    )
);

CREATE UNIQUE INDEX IF NOT EXISTS characters_name_lower_uq
    ON characters (lower(character_name));
CREATE INDEX IF NOT EXISTS characters_account_idx ON characters (account_id);

CREATE TABLE IF NOT EXISTS player_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id UUID NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
    character_id UUID NOT NULL REFERENCES characters(id) ON DELETE RESTRICT,
    token_hash BYTEA NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ,
    CONSTRAINT session_expiry_after_creation CHECK (expires_at > created_at)
);
CREATE INDEX IF NOT EXISTS sessions_account_active_idx
    ON player_sessions (account_id, expires_at)
    WHERE revoked_at IS NULL;

CREATE TABLE IF NOT EXISTS organization_definitions (
    code TEXT PRIMARY KEY,
    display_name TEXT NOT NULL
);

INSERT INTO organization_definitions (code, display_name) VALUES
    ('POLICIA', 'Polícia'),
    ('HOSPITAL', 'Hospital'),
    ('EXERCITO', 'Exército'),
    ('MIDIA', 'Mídia de Massa'),
    ('ROXO', 'Facção ROXO'),
    ('VERDE', 'Facção VERDE')
ON CONFLICT (code) DO NOTHING;

CREATE TABLE IF NOT EXISTS organization_ranks (
    organization_code TEXT NOT NULL
        REFERENCES organization_definitions(code) ON DELETE RESTRICT,
    rank_order SMALLINT NOT NULL CHECK (rank_order >= 1),
    rank_name TEXT NOT NULL,
    PRIMARY KEY (organization_code, rank_order),
    UNIQUE (organization_code, rank_name)
);

-- Ranks supplied for Dynast Rp. No generic rank ladder is substituted.
INSERT INTO organization_ranks (organization_code, rank_order, rank_name) VALUES
    ('POLICIA', 1, 'Recruta'),
    ('POLICIA', 2, 'Soldado'),
    ('POLICIA', 3, 'Cabo'),
    ('POLICIA', 4, 'Tenente policial'),
    ('POLICIA', 5, 'Comandante Geral'),
    ('HOSPITAL', 1, 'Estagiário'),
    ('HOSPITAL', 2, 'Enfermeiro'),
    ('HOSPITAL', 3, 'Médico'),
    ('HOSPITAL', 4, 'Cirurgião'),
    ('HOSPITAL', 5, 'Coordenador'),
    ('HOSPITAL', 6, 'Diretor'),
    ('EXERCITO', 1, 'Recruta'),
    ('EXERCITO', 2, 'Soldado'),
    ('EXERCITO', 3, 'Cabo'),
    ('EXERCITO', 4, 'Sargento'),
    ('EXERCITO', 5, 'Tenente'),
    ('EXERCITO', 6, 'Capitão'),
    ('EXERCITO', 7, 'General'),
    ('MIDIA', 1, 'Repórter'),
    ('MIDIA', 2, 'Jornalista'),
    ('MIDIA', 3, 'Fotógrafo'),
    ('MIDIA', 4, 'Editor'),
    ('MIDIA', 5, 'Vice diretor'),
    ('MIDIA', 6, 'Diretor chefe')
ON CONFLICT (organization_code, rank_order) DO NOTHING;

CREATE TABLE IF NOT EXISTS organization_memberships (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    character_id UUID NOT NULL REFERENCES characters(id) ON DELETE RESTRICT,
    organization_code TEXT NOT NULL
        REFERENCES organization_definitions(code) ON DELETE RESTRICT,
    rank_order SMALLINT NOT NULL,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    left_at TIMESTAMPTZ,
    FOREIGN KEY (organization_code, rank_order)
        REFERENCES organization_ranks(organization_code, rank_order)
        ON DELETE RESTRICT
);
CREATE UNIQUE INDEX IF NOT EXISTS one_active_org_per_character_uq
    ON organization_memberships (character_id)
    WHERE left_at IS NULL;

CREATE TABLE IF NOT EXISTS economy_ledger (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    character_id UUID NOT NULL REFERENCES characters(id) ON DELETE RESTRICT,
    amount BIGINT NOT NULL CHECK (amount <> 0),
    reason_code TEXT NOT NULL,
    reference_id UUID,
    created_by_account_id UUID REFERENCES accounts(id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT economy_reason_nonempty CHECK (length(trim(reason_code)) > 0)
);
CREATE INDEX IF NOT EXISTS economy_character_history_idx
    ON economy_ledger (character_id, created_at DESC);

CREATE TABLE IF NOT EXISTS admin_audit_log (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    actor_account_id UUID REFERENCES accounts(id) ON DELETE RESTRICT,
    target_account_id UUID REFERENCES accounts(id) ON DELETE RESTRICT,
    action_code TEXT NOT NULL,
    details JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT admin_action_nonempty CHECK (length(trim(action_code)) > 0)
);
CREATE INDEX IF NOT EXISTS admin_audit_created_idx
    ON admin_audit_log (created_at DESC);

CREATE TABLE IF NOT EXISTS account_bans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id UUID NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
    reason TEXT NOT NULL,
    issued_by_account_id UUID REFERENCES accounts(id) ON DELETE RESTRICT,
    starts_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,
    CONSTRAINT ban_expiry_after_start CHECK (
        expires_at IS NULL OR expires_at > starts_at
    )
);
CREATE INDEX IF NOT EXISTS account_bans_active_idx
    ON account_bans (account_id, starts_at, expires_at)
    WHERE revoked_at IS NULL;

COMMIT;

-- Operational rules to implement in the API/service layer:
-- 1. Argon2id password hashing; this schema intentionally does not implement hashing.
-- 2. Generate opaque random session tokens; store SHA-256(token) as token_hash only.
-- 3. Admin level 5 is founder-exclusive; do not seed or assign it automatically.
-- 4. Admin authorization and every economy mutation must be server-side and audited.
-- 5. Treat economy_ledger as append-only; corrections are compensating entries, not edits.
-- 6. Apply rank/organization permissions from server policy, not from client-provided values.
