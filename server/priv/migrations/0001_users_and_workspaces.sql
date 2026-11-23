-- Every currency in use today (ISO 4217, list one), not funds codes, metals,
-- SDR or test codes. exponent: number of minor-unit digits (USD 2, JPY 0,
-- KWD 3); it never changes under existing amounts. cash_exponent: the digits
-- people actually use (CLDR cashDigits): UZS has tiyins on paper, none in
-- use, so 0 — a whole amount is shown without ",00".
CREATE TABLE currencies (
  code text PRIMARY KEY CHECK (code ~ '^[A-Z]{3}$'),
  exponent smallint NOT NULL CHECK (exponent BETWEEN 0 AND 4),
  cash_exponent smallint NOT NULL CHECK (cash_exponent BETWEEN 0 AND exponent),
  name text NOT NULL
);

INSERT INTO currencies (code, exponent, cash_exponent, name) VALUES
  ('AED', 2, 2, 'UAE Dirham'),
  ('AFN', 2, 2, 'Afghani'),
  ('ALL', 2, 2, 'Lek'),
  ('AMD', 2, 0, 'Armenian Dram'),
  ('AOA', 2, 2, 'Kwanza'),
  ('ARS', 2, 2, 'Argentine Peso'),
  ('AUD', 2, 2, 'Australian Dollar'),
  ('AWG', 2, 2, 'Aruban Florin'),
  ('AZN', 2, 2, 'Azerbaijan Manat'),
  ('BAM', 2, 2, 'Convertible Mark'),
  ('BBD', 2, 2, 'Barbados Dollar'),
  ('BDT', 2, 2, 'Taka'),
  ('BHD', 3, 3, 'Bahraini Dinar'),
  ('BIF', 0, 0, 'Burundi Franc'),
  ('BMD', 2, 2, 'Bermudian Dollar'),
  ('BND', 2, 2, 'Brunei Dollar'),
  ('BOB', 2, 2, 'Boliviano'),
  ('BRL', 2, 2, 'Brazilian Real'),
  ('BSD', 2, 2, 'Bahamian Dollar'),
  ('BTN', 2, 2, 'Ngultrum'),
  ('BWP', 2, 2, 'Pula'),
  ('BYN', 2, 2, 'Belarusian Ruble'),
  ('BZD', 2, 2, 'Belize Dollar'),
  ('CAD', 2, 2, 'Canadian Dollar'),
  ('CDF', 2, 2, 'Congolese Franc'),
  ('CHF', 2, 2, 'Swiss Franc'),
  ('CLP', 0, 0, 'Chilean Peso'),
  ('CNY', 2, 2, 'Yuan Renminbi'),
  ('COP', 2, 2, 'Colombian Peso'),
  ('CRC', 2, 0, 'Costa Rican Colon'),
  ('CUP', 2, 2, 'Cuban Peso'),
  ('CVE', 2, 2, 'Cabo Verde Escudo'),
  ('CZK', 2, 0, 'Czech Koruna'),
  ('DJF', 0, 0, 'Djibouti Franc'),
  ('DKK', 2, 2, 'Danish Krone'),
  ('DOP', 2, 2, 'Dominican Peso'),
  ('DZD', 2, 2, 'Algerian Dinar'),
  ('EGP', 2, 2, 'Egyptian Pound'),
  ('ERN', 2, 2, 'Nakfa'),
  ('ETB', 2, 2, 'Ethiopian Birr'),
  ('EUR', 2, 2, 'Euro'),
  ('FJD', 2, 2, 'Fiji Dollar'),
  ('FKP', 2, 2, 'Falkland Islands Pound'),
  ('GBP', 2, 2, 'Pound Sterling'),
  ('GEL', 2, 2, 'Lari'),
  ('GHS', 2, 2, 'Ghana Cedi'),
  ('GIP', 2, 2, 'Gibraltar Pound'),
  ('GMD', 2, 2, 'Dalasi'),
  ('GNF', 0, 0, 'Guinean Franc'),
  ('GTQ', 2, 2, 'Quetzal'),
  ('GYD', 2, 0, 'Guyana Dollar'),
  ('HKD', 2, 2, 'Hong Kong Dollar'),
  ('HNL', 2, 2, 'Lempira'),
  ('HTG', 2, 2, 'Gourde'),
  ('HUF', 2, 2, 'Forint'),
  ('IDR', 2, 2, 'Rupiah'),
  ('ILS', 2, 2, 'New Israeli Sheqel'),
  ('INR', 2, 2, 'Indian Rupee'),
  ('IQD', 3, 3, 'Iraqi Dinar'),
  ('IRR', 2, 2, 'Iranian Rial'),
  ('ISK', 0, 0, 'Iceland Krona'),
  ('JMD', 2, 2, 'Jamaican Dollar'),
  ('JOD', 3, 3, 'Jordanian Dinar'),
  ('JPY', 0, 0, 'Yen'),
  ('KES', 2, 2, 'Kenyan Shilling'),
  ('KGS', 2, 2, 'Som'),
  ('KHR', 2, 2, 'Riel'),
  ('KMF', 0, 0, 'Comorian Franc'),
  ('KPW', 2, 2, 'North Korean Won'),
  ('KRW', 0, 0, 'Won'),
  ('KWD', 3, 3, 'Kuwaiti Dinar'),
  ('KYD', 2, 2, 'Cayman Islands Dollar'),
  ('KZT', 2, 2, 'Tenge'),
  ('LAK', 2, 2, 'Lao Kip'),
  ('LBP', 2, 2, 'Lebanese Pound'),
  ('LKR', 2, 2, 'Sri Lanka Rupee'),
  ('LRD', 2, 2, 'Liberian Dollar'),
  ('LSL', 2, 2, 'Loti'),
  ('LYD', 3, 3, 'Libyan Dinar'),
  ('MAD', 2, 2, 'Moroccan Dirham'),
  ('MDL', 2, 2, 'Moldovan Leu'),
  ('MGA', 2, 2, 'Malagasy Ariary'),
  ('MKD', 2, 2, 'Denar'),
  ('MMK', 2, 2, 'Kyat'),
  ('MNT', 2, 0, 'Tugrik'),
  ('MOP', 2, 2, 'Pataca'),
  ('MRU', 2, 2, 'Ouguiya'),
  ('MUR', 2, 0, 'Mauritius Rupee'),
  ('MVR', 2, 2, 'Rufiyaa'),
  ('MWK', 2, 2, 'Malawi Kwacha'),
  ('MXN', 2, 2, 'Mexican Peso'),
  ('MYR', 2, 2, 'Malaysian Ringgit'),
  ('MZN', 2, 2, 'Mozambique Metical'),
  ('NAD', 2, 2, 'Namibia Dollar'),
  ('NGN', 2, 2, 'Naira'),
  ('NIO', 2, 2, 'Cordoba Oro'),
  ('NOK', 2, 0, 'Norwegian Krone'),
  ('NPR', 2, 2, 'Nepalese Rupee'),
  ('NZD', 2, 2, 'New Zealand Dollar'),
  ('OMR', 3, 3, 'Rial Omani'),
  ('PAB', 2, 2, 'Balboa'),
  ('PEN', 2, 2, 'Sol'),
  ('PGK', 2, 2, 'Kina'),
  ('PHP', 2, 2, 'Philippine Peso'),
  ('PKR', 2, 0, 'Pakistan Rupee'),
  ('PLN', 2, 2, 'Zloty'),
  ('PYG', 0, 0, 'Guarani'),
  ('QAR', 2, 2, 'Qatari Rial'),
  ('RON', 2, 2, 'Romanian Leu'),
  ('RSD', 2, 0, 'Serbian Dinar'),
  ('RUB', 2, 2, 'Russian Ruble'),
  ('RWF', 0, 0, 'Rwanda Franc'),
  ('SAR', 2, 2, 'Saudi Riyal'),
  ('SBD', 2, 2, 'Solomon Islands Dollar'),
  ('SCR', 2, 2, 'Seychelles Rupee'),
  ('SDG', 2, 2, 'Sudanese Pound'),
  ('SEK', 2, 0, 'Swedish Krona'),
  ('SGD', 2, 2, 'Singapore Dollar'),
  ('SHP', 2, 2, 'Saint Helena Pound'),
  ('SLE', 2, 2, 'Leone'),
  ('SOS', 2, 2, 'Somali Shilling'),
  ('SRD', 2, 2, 'Surinam Dollar'),
  ('SSP', 2, 2, 'South Sudanese Pound'),
  ('STN', 2, 2, 'Dobra'),
  ('SVC', 2, 2, 'El Salvador Colon'),
  ('SYP', 2, 2, 'Syrian Pound'),
  ('SZL', 2, 2, 'Lilangeni'),
  ('THB', 2, 2, 'Baht'),
  ('TJS', 2, 2, 'Somoni'),
  ('TMT', 2, 2, 'Turkmenistan New Manat'),
  ('TND', 3, 3, 'Tunisian Dinar'),
  ('TOP', 2, 2, 'Pa''anga'),
  ('TRY', 2, 2, 'Turkish Lira'),
  ('TTD', 2, 2, 'Trinidad and Tobago Dollar'),
  ('TWD', 2, 0, 'New Taiwan Dollar'),
  ('TZS', 2, 0, 'Tanzanian Shilling'),
  ('UAH', 2, 2, 'Hryvnia'),
  ('UGX', 0, 0, 'Uganda Shilling'),
  ('USD', 2, 2, 'US Dollar'),
  ('UYU', 2, 2, 'Peso Uruguayo'),
  ('UZS', 2, 0, 'Uzbekistan Sum'),
  ('VED', 2, 2, 'Bolívar Soberano'),
  ('VES', 2, 2, 'Bolívar Soberano'),
  ('VND', 0, 0, 'Dong'),
  ('VUV', 0, 0, 'Vatu'),
  ('WST', 2, 2, 'Tala'),
  ('XAF', 0, 0, 'CFA Franc BEAC'),
  ('XCD', 2, 2, 'East Caribbean Dollar'),
  ('XCG', 2, 2, 'Caribbean Guilder'),
  ('XOF', 0, 0, 'CFA Franc BCEAO'),
  ('XPF', 0, 0, 'CFP Franc'),
  ('YER', 2, 2, 'Yemeni Rial'),
  ('ZAR', 2, 2, 'Rand'),
  ('ZMW', 2, 2, 'Zambian Kwacha'),
  ('ZWG', 2, 2, 'Zimbabwe Gold');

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
  -- Only what the user changed; defaults are Networth.Users'.
  settings jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(settings) = 'object'),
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
-- base_currency: what the workspace's total is shown in ("≈ all of it"),
-- picked when it is made.
-- deletion_scheduled_at: set by the owner; the workspace.purge job queued
-- for that moment deletes it with all its data.
-- idempotency_key/hash: a client key, so that a retried creation (a lost
-- answer, a reload) returns the workspace made by the first.
CREATE TABLE workspaces (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  name text NOT NULL CHECK (length(name) BETWEEN 1 AND 100),
  timezone text NOT NULL DEFAULT 'UTC',
  base_currency text NOT NULL REFERENCES currencies,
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
