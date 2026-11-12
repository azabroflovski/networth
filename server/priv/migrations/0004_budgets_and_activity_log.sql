-- Monthly spending limit for an expense category in one currency, effective
-- from starts_on (first day of a month) until a row with a later starts_on.
-- amount 0 ends the budget. Budgets are plans, not ledger data, so rows are
-- updated in place.
CREATE TABLE budgets (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  workspace_id uuid NOT NULL REFERENCES workspaces,
  category_id uuid NOT NULL,
  category_kind text NOT NULL DEFAULT 'expense' CHECK (category_kind = 'expense'),
  currency text NOT NULL REFERENCES currencies,
  starts_on date NOT NULL CHECK (extract(day FROM starts_on) = 1),
  amount bigint NOT NULL CHECK (amount >= 0),
  updated_by uuid NOT NULL REFERENCES users,
  inserted_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (workspace_id, category_id, category_kind) REFERENCES categories (workspace_id, id, kind),
  UNIQUE (workspace_id, category_id, currency, starts_on)
);

-- Workspace activity log: who did what to which object, written in the same
-- database transaction as the change itself.
--   action       resource.verb, e.g. account.updated, transaction.created
--   changes      {field: [old, new]} for updates
--   data         snapshot for rendering the event without loading the subject
--   xact_id      the database transaction that wrote the event
CREATE TABLE activity_log (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  workspace_id uuid NOT NULL REFERENCES workspaces,
  actor_id uuid NOT NULL REFERENCES users,
  action text NOT NULL CHECK (action ~ '^[a-z_]+\.[a-z_]+$'),
  subject_type text NOT NULL,
  subject_id uuid,
  changes jsonb NOT NULL DEFAULT '{}',
  data jsonb NOT NULL DEFAULT '{}',
  xact_id xid8 NOT NULL DEFAULT pg_current_xact_id(),
  inserted_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX activity_log_workspace_id_index ON activity_log (workspace_id, id DESC);
CREATE INDEX activity_log_subject_id_index ON activity_log (subject_id) WHERE subject_id IS NOT NULL;

CREATE TRIGGER activity_log_append_only BEFORE UPDATE OR DELETE ON activity_log
  FOR EACH ROW EXECUTE FUNCTION forbid_change();

-- Checked at commit: editing or deleting a transaction, its entries or its
-- exchange details requires an activity event about that transaction in the
-- same database transaction, so the journal cannot be bypassed by code or SQL.
-- Entries inserted with a new transaction are covered by posting itself.
CREATE FUNCTION require_transaction_event() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  tx_id uuid;
  ws_id uuid;
BEGIN
  IF TG_TABLE_NAME = 'transactions' THEN
    tx_id := OLD.id;
    ws_id := OLD.workspace_id;
  ELSIF TG_OP = 'DELETE' THEN
    tx_id := OLD.transaction_id;
    ws_id := OLD.workspace_id;
  ELSE
    tx_id := NEW.transaction_id;
    ws_id := NEW.workspace_id;
  END IF;

  IF ws_id::text = current_setting('networth.purge_workspace', true) THEN
    RETURN NULL;
  END IF;

  IF TG_OP = 'INSERT' AND EXISTS (
    SELECT 1 FROM transactions WHERE id = tx_id AND created_xact = pg_current_xact_id()
  ) THEN
    RETURN NULL;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM activity_log WHERE subject_id = tx_id AND xact_id = pg_current_xact_id()
  ) THEN
    RAISE EXCEPTION 'change of transaction % has no activity event', tx_id
      USING ERRCODE = 'check_violation', CONSTRAINT = 'transaction_logged';
  END IF;

  RETURN NULL;
END $$;

CREATE CONSTRAINT TRIGGER transactions_logged AFTER UPDATE OR DELETE ON transactions
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION require_transaction_event();
CREATE CONSTRAINT TRIGGER ledger_entries_logged AFTER INSERT OR DELETE ON ledger_entries
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION require_transaction_event();
CREATE CONSTRAINT TRIGGER exchanges_logged AFTER INSERT OR DELETE ON exchanges
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION require_transaction_event();
