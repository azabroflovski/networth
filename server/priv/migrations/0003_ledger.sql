-- Append-only rows. DELETE is allowed only while purging their workspace: the
-- purge sets the transaction-local networth.purge_workspace to its id.
CREATE FUNCTION forbid_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' AND OLD.workspace_id::text = current_setting('networth.purge_workspace', true) THEN
    RETURN OLD;
  END IF;

  RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = 'check_violation';
END $$;

-- A transaction is the user-level financial operation; its money movement lives
-- in ledger_entries. A transaction may be edited (entries and exchange details
-- are replaced, never updated row by row) or deleted; every such change must
-- have an activity log event in the same database transaction (see 0004).
--   version          bumped on every edit; edits name the version they change
--   created_xact     the database transaction that inserted the row, so that
--                    entries added later are told apart from the initial ones
--   idempotency_key  client key against duplicate posting; idempotency_hash
--                    detects reuse of a key with different parameters
CREATE TABLE transactions (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  workspace_id uuid NOT NULL REFERENCES workspaces,
  type text NOT NULL CHECK (type IN (
    'expense', 'income', 'transfer', 'exchange', 'debt', 'opening_balance', 'adjustment'
  )),
  occurred_on date NOT NULL,
  description text CHECK (length(description) <= 500),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  idempotency_key text CHECK (length(idempotency_key) BETWEEN 1 AND 100),
  idempotency_hash bytea,
  created_by uuid NOT NULL REFERENCES users,
  created_xact xid8 NOT NULL DEFAULT pg_current_xact_id(),
  inserted_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz,
  UNIQUE (workspace_id, id),
  CHECK ((idempotency_key IS NULL) = (idempotency_hash IS NULL))
);

CREATE INDEX transactions_workspace_occurred_on_index ON transactions (workspace_id, occurred_on DESC, id DESC);
CREATE UNIQUE INDEX transactions_idempotency_key_index ON transactions (workspace_id, idempotency_key);

-- Identity and provenance of a transaction never change.
CREATE FUNCTION transactions_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (NEW.id, NEW.workspace_id, NEW.created_by, NEW.created_xact, NEW.inserted_at,
      NEW.idempotency_key, NEW.idempotency_hash)
     IS DISTINCT FROM
     (OLD.id, OLD.workspace_id, OLD.created_by, OLD.created_xact, OLD.inserted_at,
      OLD.idempotency_key, OLD.idempotency_hash) THEN
    RAISE EXCEPTION 'identity of a transaction cannot change' USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END $$;

CREATE TRIGGER transactions_guard BEFORE UPDATE ON transactions
  FOR EACH ROW EXECUTE FUNCTION transactions_guard();

-- Entries and exchange details are replaced as a whole, never updated.
CREATE FUNCTION forbid_update() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION '% rows are replaced, not updated', TG_TABLE_NAME USING ERRCODE = 'check_violation';
END $$;

-- amount is in minor units of the account currency: positive = debit, negative = credit.
-- Categories live on entries of income/expense accounts, so one operation can be
-- split across several categories. account_kind copies the account's kind (checked
-- by the FK) and makes the category FK reject categories on other accounts and
-- categories of the wrong kind.
CREATE TABLE ledger_entries (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  workspace_id uuid NOT NULL,
  transaction_id uuid NOT NULL,
  account_id uuid NOT NULL,
  currency text NOT NULL,
  account_kind text NOT NULL,
  amount bigint NOT NULL CHECK (amount <> 0),
  category_id uuid,
  FOREIGN KEY (workspace_id, transaction_id) REFERENCES transactions (workspace_id, id),
  FOREIGN KEY (workspace_id, account_id, currency, account_kind)
    REFERENCES accounts (workspace_id, id, currency, kind),
  FOREIGN KEY (workspace_id, category_id, account_kind) REFERENCES categories (workspace_id, id, kind)
);

CREATE INDEX ledger_entries_transaction_id_index ON ledger_entries (transaction_id);
CREATE INDEX ledger_entries_account_id_index ON ledger_entries (account_id) INCLUDE (amount);
CREATE INDEX ledger_entries_category_id_index ON ledger_entries (category_id) WHERE category_id IS NOT NULL;

CREATE TRIGGER ledger_entries_no_update BEFORE UPDATE ON ledger_entries
  FOR EACH ROW EXECUTE FUNCTION forbid_update();

-- Details of a currency exchange as the user entered them.
-- rate = to_amount / from_amount in major units. fee_amount is charged in the
-- source currency on top of from_amount and posted as an expense line.
CREATE TABLE exchanges (
  transaction_id uuid PRIMARY KEY,
  workspace_id uuid NOT NULL,
  from_account_id uuid NOT NULL,
  from_amount bigint NOT NULL CHECK (from_amount > 0),
  from_currency text NOT NULL,
  to_account_id uuid NOT NULL,
  to_amount bigint NOT NULL CHECK (to_amount > 0),
  to_currency text NOT NULL,
  rate numeric NOT NULL CHECK (rate > 0),
  fee_amount bigint NOT NULL DEFAULT 0 CHECK (fee_amount >= 0),
  FOREIGN KEY (workspace_id, transaction_id) REFERENCES transactions (workspace_id, id),
  FOREIGN KEY (workspace_id, from_account_id, from_currency) REFERENCES accounts (workspace_id, id, currency),
  FOREIGN KEY (workspace_id, to_account_id, to_currency) REFERENCES accounts (workspace_id, id, currency),
  CHECK (from_currency <> to_currency)
);

CREATE TRIGGER exchanges_no_update BEFORE UPDATE ON exchanges
  FOR EACH ROW EXECUTE FUNCTION forbid_update();

-- Tags classify a whole transaction and never affect the ledger, so they may change.
CREATE TABLE transaction_tags (
  workspace_id uuid NOT NULL,
  transaction_id uuid NOT NULL,
  tag_id uuid NOT NULL,
  PRIMARY KEY (transaction_id, tag_id),
  FOREIGN KEY (workspace_id, transaction_id) REFERENCES transactions (workspace_id, id),
  FOREIGN KEY (workspace_id, tag_id) REFERENCES tags (workspace_id, id) ON DELETE CASCADE
);

CREATE INDEX transaction_tags_tag_id_index ON transaction_tags (tag_id);

-- Checked at commit: every transaction has at least two entries and its
-- debits equal its credits in each currency, also after entries are replaced.
CREATE FUNCTION check_transaction_balanced() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  tx_id uuid;
BEGIN
  IF TG_TABLE_NAME = 'transactions' THEN
    tx_id := NEW.id;
  ELSIF TG_OP = 'DELETE' THEN
    tx_id := OLD.transaction_id;
  ELSE
    tx_id := NEW.transaction_id;
  END IF;

  -- Entries of a deleted transaction leave nothing to check.
  IF NOT EXISTS (SELECT 1 FROM transactions WHERE id = tx_id) THEN
    RETURN NULL;
  END IF;

  IF (SELECT count(*) FROM ledger_entries WHERE transaction_id = tx_id) < 2 THEN
    RAISE EXCEPTION 'transaction % has fewer than two ledger entries', tx_id
      USING ERRCODE = 'check_violation', CONSTRAINT = 'transaction_balanced';
  END IF;

  IF EXISTS (
    SELECT 1 FROM ledger_entries WHERE transaction_id = tx_id
    GROUP BY currency HAVING sum(amount) <> 0
  ) THEN
    RAISE EXCEPTION 'transaction % is not balanced', tx_id
      USING ERRCODE = 'check_violation', CONSTRAINT = 'transaction_balanced';
  END IF;

  RETURN NULL;
END $$;

CREATE CONSTRAINT TRIGGER transactions_balanced AFTER INSERT ON transactions
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION check_transaction_balanced();
CREATE CONSTRAINT TRIGGER ledger_entries_balanced AFTER INSERT OR DELETE ON ledger_entries
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION check_transaction_balanced();
