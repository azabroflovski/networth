-- exponent: number of minor-unit digits (USD 2, JPY 0, KWD 3).
CREATE TABLE currencies (
  code text PRIMARY KEY CHECK (code ~ '^[A-Z]{3}$'),
  exponent smallint NOT NULL CHECK (exponent BETWEEN 0 AND 4),
  name text NOT NULL
);

INSERT INTO currencies (code, exponent, name) VALUES
  ('USD', 2, 'US Dollar'),
  ('EUR', 2, 'Euro'),
  ('GBP', 2, 'Pound Sterling'),
  ('CHF', 2, 'Swiss Franc'),
  ('CNY', 2, 'Yuan Renminbi'),
  ('RUB', 2, 'Russian Ruble'),
  ('UZS', 2, 'Uzbekistan Sum'),
  ('KZT', 2, 'Tenge'),
  ('KGS', 2, 'Som'),
  ('TRY', 2, 'Turkish Lira'),
  ('AED', 2, 'UAE Dirham'),
  ('JPY', 0, 'Yen'),
  ('KRW', 0, 'Won'),
  ('KWD', 3, 'Kuwaiti Dinar'),
  ('BHD', 3, 'Bahraini Dinar');

-- A person the user lends to or borrows from. What is owed either way is
-- one account of type person per currency (see accounts).
CREATE TABLE people (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  workspace_id uuid NOT NULL REFERENCES workspaces,
  name text NOT NULL CHECK (length(name) BETWEEN 1 AND 100),
  description text CHECK (length(description) <= 500),
  inserted_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (workspace_id, id)
);

CREATE UNIQUE INDEX people_name_index
  ON people (workspace_id, casefold(name COLLATE pg_unicode_fast));

-- User accounts hold or owe money: assets (cash, bank, card, deposit,
-- savings) and liabilities (credit_card, loan). The settlement with a person
-- is a person account, an asset whose balance is what the person owes me and
-- goes negative when I owe them; its name is the person's, kept by
-- accounts_person_name. System accounts (income, expense,
-- opening_balance, exchange, adjustment) are the counterparts that keep every
-- transaction balanced; there is at most one per workspace, type and currency.
-- idempotency_key/hash: a client key against duplicate creation on retry and
-- a hash of the request to detect reuse of the key with other params.
CREATE TABLE accounts (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  workspace_id uuid NOT NULL REFERENCES workspaces,
  name text NOT NULL CHECK (length(name) BETWEEN 1 AND 100),
  type text NOT NULL CHECK (type IN (
    'cash', 'bank', 'card', 'deposit', 'savings', 'person', 'credit_card', 'loan',
    'income', 'expense', 'opening_balance', 'exchange', 'adjustment'
  )),
  kind text NOT NULL GENERATED ALWAYS AS (
    CASE
      WHEN type IN ('cash', 'bank', 'card', 'deposit', 'savings', 'person') THEN 'asset'
      WHEN type IN ('credit_card', 'loan') THEN 'liability'
      WHEN type = 'income' THEN 'income'
      WHEN type = 'expense' THEN 'expense'
      ELSE 'equity'
    END
  ) STORED,
  system boolean NOT NULL GENERATED ALWAYS AS (
    type IN ('income', 'expense', 'opening_balance', 'exchange', 'adjustment')
  ) STORED,
  currency text NOT NULL REFERENCES currencies,
  person_id uuid,
  description text CHECK (length(description) <= 500),
  archived_at timestamptz,
  idempotency_key text CHECK (length(idempotency_key) BETWEEN 1 AND 100),
  idempotency_hash bytea,
  inserted_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (workspace_id, id, currency),
  UNIQUE (workspace_id, id, currency, kind),
  FOREIGN KEY (workspace_id, person_id) REFERENCES people (workspace_id, id),
  CHECK ((type = 'person') = (person_id IS NOT NULL)),
  CHECK ((idempotency_key IS NULL) = (idempotency_hash IS NULL))
);

CREATE INDEX accounts_workspace_id_index ON accounts (workspace_id);
CREATE UNIQUE INDEX accounts_system_index ON accounts (workspace_id, type, currency) WHERE system;
-- Names are compared case-folded by Unicode, whatever the database locale
-- (lower() leaves Cyrillic as is under C): "Карта" and "карта" are one.
-- A name is unique within its currency: "Карта" in UZS and in USD may both be.
CREATE UNIQUE INDEX accounts_name_index
  ON accounts (workspace_id, casefold(name COLLATE pg_unicode_fast), currency)
  WHERE NOT system AND person_id IS NULL AND archived_at IS NULL;
-- A person has at most one open account per currency.
CREATE UNIQUE INDEX accounts_person_index
  ON accounts (person_id, currency) WHERE person_id IS NOT NULL AND archived_at IS NULL;
CREATE UNIQUE INDEX accounts_idempotency_key_index ON accounts (workspace_id, idempotency_key);

CREATE FUNCTION accounts_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (NEW.workspace_id, NEW.type, NEW.currency, NEW.person_id)
     IS DISTINCT FROM (OLD.workspace_id, OLD.type, OLD.currency, OLD.person_id) THEN
    RAISE EXCEPTION 'account workspace, type, currency and person are immutable' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER accounts_guard BEFORE UPDATE ON accounts
  FOR EACH ROW EXECUTE FUNCTION accounts_guard();

-- A person account is named after its person: the name is copied on every
-- write, and renaming the person renames their accounts.
CREATE FUNCTION accounts_person_name() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.person_id IS NOT NULL THEN
    NEW.name := (SELECT name FROM people WHERE id = NEW.person_id);
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER accounts_person_name BEFORE INSERT OR UPDATE ON accounts
  FOR EACH ROW EXECUTE FUNCTION accounts_person_name();

CREATE FUNCTION people_rename_accounts() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  UPDATE accounts SET name = NEW.name WHERE person_id = NEW.id;
  RETURN NULL;
END $$;

CREATE TRIGGER people_rename_accounts AFTER UPDATE OF name ON people
  FOR EACH ROW EXECUTE FUNCTION people_rename_accounts();

-- Two levels at most: a category or a subcategory of a top-level category.
-- A subcategory has the same kind as its parent (enforced by the composite FK).
CREATE TABLE categories (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  workspace_id uuid NOT NULL REFERENCES workspaces,
  parent_id uuid,
  kind text NOT NULL CHECK (kind IN ('expense', 'income')),
  name text NOT NULL CHECK (length(name) BETWEEN 1 AND 100),
  system boolean NOT NULL DEFAULT false,
  archived_at timestamptz,
  inserted_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (workspace_id, id, kind),
  FOREIGN KEY (workspace_id, parent_id, kind) REFERENCES categories (workspace_id, id, kind)
);

CREATE INDEX categories_workspace_id_index ON categories (workspace_id);
CREATE UNIQUE INDEX categories_name_index
  ON categories (workspace_id, kind, parent_id, casefold(name COLLATE pg_unicode_fast))
  NULLS NOT DISTINCT;

CREATE FUNCTION categories_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND (NEW.workspace_id, NEW.kind, NEW.parent_id) IS DISTINCT FROM (OLD.workspace_id, OLD.kind, OLD.parent_id) THEN
    RAISE EXCEPTION 'category workspace, kind and parent are immutable' USING ERRCODE = 'check_violation';
  END IF;

  IF TG_OP = 'INSERT' AND NEW.parent_id IS NOT NULL
     AND EXISTS (SELECT 1 FROM categories WHERE id = NEW.parent_id AND parent_id IS NOT NULL) THEN
    RAISE EXCEPTION 'categories can be nested one level deep' USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END $$;

CREATE TRIGGER categories_guard BEFORE INSERT OR UPDATE ON categories
  FOR EACH ROW EXECUTE FUNCTION categories_guard();

CREATE TABLE tags (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  workspace_id uuid NOT NULL REFERENCES workspaces,
  name text NOT NULL CHECK (length(name) BETWEEN 1 AND 50),
  color text CHECK (color ~ '^#[0-9a-f]{6}$'),
  inserted_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (workspace_id, id)
);

CREATE UNIQUE INDEX tags_name_index
  ON tags (workspace_id, casefold(name COLLATE pg_unicode_fast));
