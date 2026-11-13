-- A planned operation that repeats: a template with a schedule. It writes
-- nothing to the ledger by itself; paying it posts an ordinary transaction.
-- Dates come from anchor_on: anchor + n * every units, so a monthly payment
-- on the 31st falls on the 28th in February and on the 31st again in March.
-- amount is in the currency of the account; null means it differs every time.
CREATE TABLE recurring (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  workspace_id uuid NOT NULL REFERENCES workspaces,
  type text NOT NULL CHECK (type IN ('expense', 'income', 'transfer')),
  account_id uuid NOT NULL,
  to_account_id uuid,
  currency text NOT NULL REFERENCES currencies,
  category_id uuid,
  category_kind text GENERATED ALWAYS AS (
    CASE WHEN type IN ('expense', 'income') THEN type END
  ) STORED,
  amount bigint CHECK (amount > 0),
  description text CHECK (length(description) <= 500),
  unit text NOT NULL CHECK (unit IN ('week', 'month', 'year')),
  every smallint NOT NULL DEFAULT 1 CHECK (every BETWEEN 1 AND 12),
  anchor_on date NOT NULL,
  auto boolean NOT NULL DEFAULT false,
  paused_at timestamptz,
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  created_by uuid NOT NULL REFERENCES users,
  inserted_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz,
  UNIQUE (workspace_id, id),
  -- Both accounts in the template's currency: a transfer never needs a rate.
  FOREIGN KEY (workspace_id, account_id, currency) REFERENCES accounts (workspace_id, id, currency),
  FOREIGN KEY (workspace_id, to_account_id, currency) REFERENCES accounts (workspace_id, id, currency),
  FOREIGN KEY (workspace_id, category_id, category_kind) REFERENCES categories (workspace_id, id, kind),
  CHECK ((type = 'transfer') = (to_account_id IS NOT NULL)),
  CHECK (type <> 'transfer' OR category_id IS NULL),
  CHECK (to_account_id <> account_id)
);

CREATE INDEX recurring_workspace_id_index ON recurring (workspace_id);

-- What happened to each date of a template: paid by a transaction, or
-- skipped (transaction_id is null). A date is due while it has no row here,
-- so it cannot be paid twice; deleting the transaction makes it due again.
CREATE TABLE recurring_payments (
  recurring_id uuid NOT NULL,
  workspace_id uuid NOT NULL,
  due_on date NOT NULL,
  transaction_id uuid UNIQUE,
  inserted_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (recurring_id, due_on),
  FOREIGN KEY (workspace_id, recurring_id) REFERENCES recurring (workspace_id, id) ON DELETE CASCADE,
  FOREIGN KEY (workspace_id, transaction_id) REFERENCES transactions (workspace_id, id) ON DELETE CASCADE
);
