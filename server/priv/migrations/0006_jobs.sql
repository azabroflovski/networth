-- Background work, queued in the database (Networth.Jobs). A job is put in
-- with the change that needs it, in the same transaction, and run by the
-- runner once run_at has come.
--   kind       resource.verb, e.g. workspace.purge, rates.fetch
--   key        while a job is pending or running, no other with the same key
--              is: a periodic job is not doubled, a purge not queued twice
--   attempt    how many times it was started
--   errors     [{attempt, at, error}] of the failed attempts
--   result     what the last successful run did, for whoever looks
-- State: pending (waits for run_at) -> running -> done; a failure goes back
-- to pending with a later run_at, or to failed after max_attempts; a pending
-- job can be cancelled.
CREATE TABLE jobs (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  kind text NOT NULL,
  args jsonb NOT NULL DEFAULT '{}',
  key text,
  state text NOT NULL DEFAULT 'pending'
    CHECK (state IN ('pending', 'running', 'done', 'failed', 'cancelled')),
  run_at timestamptz NOT NULL DEFAULT now(),
  attempt integer NOT NULL DEFAULT 0 CHECK (attempt >= 0),
  max_attempts integer NOT NULL CHECK (max_attempts > 0),
  errors jsonb NOT NULL DEFAULT '[]',
  result jsonb,
  inserted_at timestamptz NOT NULL DEFAULT now(),
  started_at timestamptz,
  finished_at timestamptz,
  CHECK ((state = 'running') = (started_at IS NOT NULL AND finished_at IS NULL))
);

CREATE UNIQUE INDEX jobs_key_index ON jobs (key) WHERE state IN ('pending', 'running');
CREATE INDEX jobs_due_index ON jobs (run_at) WHERE state = 'pending';
CREATE INDEX jobs_kind_index ON jobs (kind, inserted_at DESC);
