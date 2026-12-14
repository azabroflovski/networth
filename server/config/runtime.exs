import Config

database_url =
  case config_env() do
    :test ->
      System.get_env(
        "TEST_DATABASE_URL",
        "postgres://postgres:postgres@localhost:5432/networth_test"
      )

    :dev ->
      System.get_env("DATABASE_URL", "postgres://postgres:postgres@localhost:5432/networth_dev")

    :prod ->
      System.fetch_env!("DATABASE_URL")
  end

config :networth,
  database_url: database_url,
  pool_size: String.to_integer(System.get_env("POOL_SIZE", "10")),
  port: String.to_integer(System.get_env("PORT", "4000")),
  # HOST=127.0.0.1 behind a proxy on the same machine; every address by default.
  ip:
    (case :inet.parse_address(String.to_charlist(System.get_env("HOST", "0.0.0.0"))) do
       {:ok, ip} -> ip
       {:error, _} -> raise "HOST is not an IP address"
     end),
  server: config_env() != :test,
  jobs_runner: config_env() != :test,
  secure_cookies: config_env() == :prod,
  # The app's own address, where providers send people back.
  public_url:
    if(config_env() == :prod,
      do: System.fetch_env!("PUBLIC_URL"),
      else: System.get_env("PUBLIC_URL", "http://localhost:5173")
    )

# Mail goes through Resend once its key is set, to the log until then.
if config_env() != :test do
  config :networth,
    mail:
      if(key = System.get_env("RESEND_API_KEY"),
        do: {:resend, key, System.get_env("MAIL_FROM", "networth <onboarding@resend.dev>")},
        else: :log
      )
end

# A provider is on once its keys are set.
if config_env() != :test do
  config :networth,
    providers: [
      google: [
        client_id: System.get_env("GOOGLE_CLIENT_ID"),
        client_secret: System.get_env("GOOGLE_CLIENT_SECRET")
      ],
      github: [
        client_id: System.get_env("GITHUB_CLIENT_ID"),
        client_secret: System.get_env("GITHUB_CLIENT_SECRET")
      ]
    ]
end
