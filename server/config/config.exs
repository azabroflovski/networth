import Config

config :networth,
  # PBKDF2-HMAC-SHA256 iterations, OWASP 2023 recommendation.
  password_iterations: 600_000,
  token_ttl_days: 30,
  workspace_deletion_delay_days: 7,
  # {attempts, window in ms}: failed logins per email, all logins per client IP.
  login_limits: [per_email: {5, :timer.minutes(15)}, per_ip: {20, :timer.minutes(5)}],
  # {codes sent, window in ms}: sign-in codes per email, per client IP.
  code_limits: [per_email: {5, :timer.minutes(15)}, per_ip: {20, :timer.minutes(15)}],
  # Where mail goes: :log until a mail service is set up (config/runtime.exs
  # sets Resend when its key is there); :test hands it to the calling process.
  mail: :log

# The request id from Plug.RequestId ties every log line to its request.
config :logger, :default_formatter, metadata: [:request_id]

if config_env() == :test do
  config :networth,
    password_iterations: 1_000,
    mail: :test,
    providers: [
      google: [client_id: "test-client", client_secret: "test-secret"],
      github: [client_id: "test-client", client_secret: "test-secret"]
    ],
    http_adapter: {Assent.HTTPAdapter.Req, plug: {Req.Test, Networth.Auth.OAuth}},
    cbu_req: [plug: {Req.Test, Networth.Rates.CBU}],
    ecb_req: [plug: {Req.Test, Networth.Rates.ECB}]

  config :logger, level: :warning
end
