-- A person. Their email is the account: a code sent to it (email_codes) or
-- a provider that vouches for it (user_identities) proves it, and
-- email_verified_at says when it was first proved; invitations by email go
-- only to verified ones. A password is optional, set by the person.
CREATE TABLE users (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  email text NOT NULL CHECK (email = lower(email) AND length(email) BETWEEN 3 AND 254),
  name text NOT NULL CHECK (length(name) BETWEEN 1 AND 100),
  email_verified_at timestamptz,
  password_hash text,
  language text NOT NULL CHECK (language IN ('en', 'ru')),
  inserted_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX users_email_index ON users (email);

-- A signed-in device. It is presented by a bearer token (or the session
-- cookie holding it), of which only a SHA-256 hash is stored. method is how
-- it signed in ('code', 'password' or a provider); user_agent and ip are as
-- seen at sign-in; last_seen_at is refreshed at most every few minutes, so
-- the list of sessions can tell the devices apart.
CREATE TABLE user_sessions (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  user_id uuid NOT NULL REFERENCES users ON DELETE CASCADE,
  token_hash bytea NOT NULL,
  method text NOT NULL CHECK (method ~ '^[a-z_]{1,30}$'),
  user_agent text CHECK (length(user_agent) <= 500),
  ip text CHECK (length(ip) <= 45),
  expires_at timestamptz NOT NULL,
  last_seen_at timestamptz NOT NULL DEFAULT now(),
  inserted_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX user_sessions_token_hash_index ON user_sessions (token_hash);
CREATE INDEX user_sessions_user_id_index ON user_sessions (user_id);

-- A way in through a provider (Google, GitHub, …): the person as the provider
-- knows them. subject is the provider's lasting id for them (an email may
-- change there); email and email_verified are what the provider said, kept
-- for showing and for linking. One per provider and person.
CREATE TABLE user_identities (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  user_id uuid NOT NULL REFERENCES users ON DELETE CASCADE,
  provider text NOT NULL CHECK (provider ~ '^[a-z_]{1,30}$'),
  subject text NOT NULL CHECK (length(subject) BETWEEN 1 AND 255),
  email text CHECK (email = lower(email)),
  email_verified boolean NOT NULL DEFAULT false,
  inserted_at timestamptz NOT NULL DEFAULT now(),
  last_used_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX user_identities_subject_index ON user_identities (provider, subject);
CREATE UNIQUE INDEX user_identities_user_index ON user_identities (user_id, provider);

-- A one-time code sent to an email, which proves the address: to sign in or
-- up. One live code per email (a new one replaces it); only its hash is kept;
-- it lives ten minutes and takes five tries.
CREATE TABLE email_codes (
  email text PRIMARY KEY CHECK (email = lower(email)),
  code_hash bytea NOT NULL,
  attempts integer NOT NULL DEFAULT 0,
  expires_at timestamptz NOT NULL
);

-- A sign-in through a provider under way, between leaving for the provider
-- and coming back. Found by the hash of its state, which the browser also
-- keeps in a cookie (the sign-in is bound to it); session_params are what the
-- provider's flow needs back (PKCE verifier, nonce). user_id is set when a
-- signed-in person links the provider from their profile. Lives ten minutes.
CREATE TABLE oauth_requests (
  state_hash bytea PRIMARY KEY,
  provider text NOT NULL CHECK (provider ~ '^[a-z_]{1,30}$'),
  session_params jsonb NOT NULL,
  return_to text CHECK (return_to ~ '^/'),
  user_id uuid REFERENCES users ON DELETE CASCADE,
  language text CHECK (language IN ('en', 'ru')),
  expires_at timestamptz NOT NULL
);

-- timezone (IANA name) defines "today" for the workspace: default operation
-- dates and period boundaries. Validated by the application against
-- pg_timezone_names.
-- deletion_scheduled_at: set by the owner; a periodic job purges the
-- workspace with all its data once that moment has passed.
-- idempotency_key/hash: a client key, so that a retried creation (a lost
-- answer, a reload) returns the workspace made by the first.
CREATE TABLE workspaces (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  name text NOT NULL CHECK (length(name) BETWEEN 1 AND 100),
  timezone text NOT NULL DEFAULT 'UTC',
  deletion_scheduled_at timestamptz,
  idempotency_key text CHECK (length(idempotency_key) BETWEEN 1 AND 100),
  idempotency_hash bytea,
  inserted_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((idempotency_key IS NULL) = (idempotency_hash IS NULL))
);

CREATE UNIQUE INDEX workspaces_idempotency_key_index ON workspaces (idempotency_key);

CREATE INDEX workspaces_deletion_scheduled_at_index
  ON workspaces (deletion_scheduled_at) WHERE deletion_scheduled_at IS NOT NULL;

CREATE TABLE workspace_members (
  workspace_id uuid NOT NULL REFERENCES workspaces,
  user_id uuid NOT NULL REFERENCES users,
  role text NOT NULL CHECK (role IN ('owner', 'member')),
  inserted_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (workspace_id, user_id)
);

CREATE INDEX workspace_members_user_id_index ON workspace_members (user_id);

-- Every workspace keeps at least one owner. Checked at commit; the workspace
-- row is locked first so that two concurrent changes (two owners leaving at
-- once) are serialized and the second one sees the first.
CREATE FUNCTION check_workspace_has_owner() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM 1 FROM workspaces WHERE id = OLD.workspace_id FOR UPDATE;

  IF FOUND AND NOT EXISTS (
    SELECT 1 FROM workspace_members WHERE workspace_id = OLD.workspace_id AND role = 'owner'
  ) THEN
    RAISE EXCEPTION 'workspace % must keep at least one owner', OLD.workspace_id
      USING ERRCODE = 'check_violation', CONSTRAINT = 'workspace_has_owner';
  END IF;

  RETURN NULL;
END $$;

CREATE CONSTRAINT TRIGGER workspace_members_has_owner AFTER UPDATE OR DELETE ON workspace_members
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION check_workspace_has_owner();

-- An invitation is addressed to an email and grants the member role once
-- accepted by the user registered with that email.
CREATE TABLE workspace_invitations (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  workspace_id uuid NOT NULL REFERENCES workspaces,
  email text NOT NULL CHECK (email = lower(email)),
  invited_by uuid NOT NULL REFERENCES users,
  accepted_by uuid REFERENCES users,
  accepted_at timestamptz,
  inserted_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((accepted_by IS NULL) = (accepted_at IS NULL))
);

CREATE UNIQUE INDEX workspace_invitations_pending_index
  ON workspace_invitations (workspace_id, email) WHERE accepted_at IS NULL;
CREATE INDEX workspace_invitations_email_index
  ON workspace_invitations (email) WHERE accepted_at IS NULL;
