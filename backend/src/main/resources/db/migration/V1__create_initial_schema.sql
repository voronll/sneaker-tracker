-- =============================================================
-- V1: schema inicial do Sneaker Tracker (ver docs/database.md)
-- =============================================================

CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- -------------------------------------------------------------
-- Usuários e autenticação
-- -------------------------------------------------------------
CREATE TABLE users (
    id            UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    username      VARCHAR(30)  NOT NULL,
    email         VARCHAR(255) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    display_name  VARCHAR(60),
    bio           TEXT,
    avatar_url    VARCHAR(500),
    role          VARCHAR(20)  NOT NULL DEFAULT 'USER',
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),

    CONSTRAINT chk_users_role CHECK (role IN ('USER', 'MODERATOR', 'ADMIN'))
);

-- Unicidade case-insensitive: "Eduardo" e "eduardo" são o mesmo usuário.
CREATE UNIQUE INDEX uq_users_username ON users (lower(username));
CREATE UNIQUE INDEX uq_users_email    ON users (lower(email));

CREATE TABLE refresh_tokens (
    id         UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id    UUID         NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    token_hash VARCHAR(255) NOT NULL UNIQUE,
    expires_at TIMESTAMPTZ  NOT NULL,
    revoked_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE INDEX idx_refresh_tokens_user ON refresh_tokens (user_id);

-- -------------------------------------------------------------
-- Catálogo
-- -------------------------------------------------------------
CREATE TABLE brands (
    id         UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    name       VARCHAR(100) NOT NULL,
    slug       VARCHAR(120) NOT NULL UNIQUE,
    logo_url   VARCHAR(500),
    created_at TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE sneakers (
    id                 UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    brand_id           UUID         NOT NULL REFERENCES brands (id),
    name               VARCHAR(255) NOT NULL,
    model              VARCHAR(255),
    colorway           VARCHAR(255),
    sku                VARCHAR(100) UNIQUE,  -- opcional: NULLs não conflitam
    slug               VARCHAR(255) NOT NULL UNIQUE,
    release_date       DATE,
    gender             VARCHAR(20),
    retail_price_cents INTEGER,
    retail_currency    CHAR(3),
    description        TEXT,
    image_url          VARCHAR(1000),
    status             VARCHAR(20)  NOT NULL DEFAULT 'PUBLISHED',
    created_by         UUID         REFERENCES users (id) ON DELETE SET NULL,
    created_at         TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at         TIMESTAMPTZ  NOT NULL DEFAULT now(),

    CONSTRAINT chk_sneakers_status CHECK (status IN ('PUBLISHED', 'PENDING')),
    CONSTRAINT chk_sneakers_price  CHECK (retail_price_cents IS NULL OR retail_price_cents >= 0),
    -- Preço e moeda andam juntos: ou os dois, ou nenhum.
    CONSTRAINT chk_sneakers_price_currency
        CHECK ((retail_price_cents IS NULL) = (retail_currency IS NULL))
);

CREATE INDEX idx_sneakers_brand ON sneakers (brand_id);
-- Busca tolerante a erros de digitação ("supermodifed" encontra "Supermodified").
CREATE INDEX idx_sneakers_name_trgm ON sneakers USING gin (name gin_trgm_ops);

CREATE TABLE external_refs (
    sneaker_id     UUID         NOT NULL REFERENCES sneakers (id) ON DELETE CASCADE,
    provider       VARCHAR(30)  NOT NULL,
    external_id    VARCHAR(255) NOT NULL,
    external_slug  VARCHAR(255),
    enriched       BOOLEAN      NOT NULL DEFAULT FALSE,
    last_synced_at TIMESTAMPTZ,

    PRIMARY KEY (provider, external_id),
    CONSTRAINT uq_external_refs_sneaker_provider UNIQUE (sneaker_id, provider)
);

-- -------------------------------------------------------------
-- Interação
-- -------------------------------------------------------------
CREATE TABLE reviews (
    id         UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id    UUID        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    sneaker_id UUID        NOT NULL REFERENCES sneakers (id) ON DELETE CASCADE,
    rating     SMALLINT    NOT NULL,
    body       TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    -- 1..10 representa 0,5 a 5 estrelas (rating / 2.0)
    CONSTRAINT chk_reviews_rating CHECK (rating BETWEEN 1 AND 10),
    -- Uma review por usuário por sneaker (editável)
    CONSTRAINT uq_reviews_user_sneaker UNIQUE (user_id, sneaker_id)
);

CREATE INDEX idx_reviews_sneaker ON reviews (sneaker_id);

CREATE TABLE favorite_sneakers (
    user_id    UUID        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    sneaker_id UUID        NOT NULL REFERENCES sneakers (id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, sneaker_id)
);

CREATE TABLE favorite_brands (
    user_id    UUID        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    brand_id   UUID        NOT NULL REFERENCES brands (id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, brand_id)
);

CREATE TABLE lists (
    id          UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID         NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    title       VARCHAR(120) NOT NULL,
    description TEXT,
    is_public   BOOLEAN      NOT NULL DEFAULT TRUE,
    is_ranked   BOOLEAN      NOT NULL DEFAULT FALSE,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE INDEX idx_lists_user ON lists (user_id);

CREATE TABLE list_items (
    list_id    UUID    NOT NULL REFERENCES lists (id) ON DELETE CASCADE,
    sneaker_id UUID    NOT NULL REFERENCES sneakers (id) ON DELETE CASCADE,
    position   INTEGER NOT NULL,
    note       TEXT,
    PRIMARY KEY (list_id, sneaker_id),
    CONSTRAINT chk_list_items_position CHECK (position >= 1)
);
