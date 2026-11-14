-- Signing in by a one-time code sent to the email, which proves the address.
-- One live code per email (a new one replaces it); only its hash is kept; it
-- lives ten minutes and takes five tries. A password is the person's choice,
-- set in the app once signed in.
CREATE TABLE login_codes (
  email text PRIMARY KEY,
  code_hash bytea NOT NULL,
  attempts integer NOT NULL DEFAULT 0,
  expires_at timestamptz NOT NULL
);

ALTER TABLE users ALTER COLUMN password_hash DROP NOT NULL;
