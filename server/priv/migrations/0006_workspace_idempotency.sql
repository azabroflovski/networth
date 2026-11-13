-- A workspace made with a client key: a retried request (a lost answer, a
-- reload) returns the one made by the first instead of making another.
ALTER TABLE workspaces
  ADD COLUMN idempotency_key text CHECK (length(idempotency_key) BETWEEN 1 AND 100),
  ADD COLUMN idempotency_hash bytea,
  ADD CHECK ((idempotency_key IS NULL) = (idempotency_hash IS NULL));

CREATE UNIQUE INDEX workspaces_idempotency_key_index ON workspaces (idempotency_key);
