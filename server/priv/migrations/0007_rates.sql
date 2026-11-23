-- Exchange rates, for estimating a total in one currency; they never touch
-- the ledger. Every rate is a pair: one unit of currency is worth rate units
-- of quote, from on_date (starts_on) until a later one.

-- Rates of the sources (Networth.Rates.Sources), as each gives them: the
-- ECB quotes one euro in every currency, the Central Bank of Uzbekistan
-- every currency in UZS. Shared by every workspace; written by the
-- rates.fetch job only.
CREATE TABLE exchange_rates (
  source text NOT NULL CHECK (source IN ('ecb', 'cbu')),
  currency text NOT NULL REFERENCES currencies,
  quote text NOT NULL REFERENCES currencies,
  on_date date NOT NULL,
  rate numeric NOT NULL CHECK (rate > 0),
  fetched_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (source, currency, quote, on_date),
  CHECK (currency <> quote)
);

-- A workspace's own rates (Networth.Rates.Custom), kept the way round they
-- were typed ("1 USD = 12700 UZS" stays that), each from starts_on; a null
-- rate goes back to the sources' from that day. One per pair and day,
-- whichever way round. They come before the sources'.
CREATE TABLE custom_rates (
  workspace_id uuid NOT NULL REFERENCES workspaces,
  currency text NOT NULL REFERENCES currencies,
  quote text NOT NULL REFERENCES currencies,
  starts_on date NOT NULL,
  rate numeric CHECK (rate > 0),
  created_by uuid NOT NULL REFERENCES users,
  inserted_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (workspace_id, currency, quote, starts_on),
  CHECK (currency <> quote)
);

CREATE UNIQUE INDEX custom_rates_pair_index
  ON custom_rates (workspace_id, least(currency, quote), greatest(currency, quote), starts_on);
