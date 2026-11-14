defmodule Networth.FakeProvider do
  @moduledoc """
  Google and GitHub as a test sees them, without the network: Google's
  OpenID configuration, token endpoint and keys answered through `Req.Test`,
  with an `id_token` signed with a key made here; GitHub's token, user and
  emails. `start/0` answers in the test's process; `serve/2` sets what the
  next Google token says, `serve_github/2` what GitHub says next.
  """

  @issuer "https://accounts.google.com"

  def key do
    case :persistent_term.get({__MODULE__, :key}, nil) do
      nil ->
        key = :public_key.generate_key({:rsa, 2048, 65_537})
        :persistent_term.put({__MODULE__, :key}, key)
        key

      key ->
        key
    end
  end

  @doc "The next token carries `claims` and `nonce`."
  def serve(claims, nonce), do: Process.put(__MODULE__, Map.put(claims, "nonce", nonce))

  @doc "GitHub's next answers: the user and their emails."
  def serve_github(user, emails), do: Process.put({__MODULE__, :github}, {user, emails})

  @doc "Answers the provider's requests in this test."
  def start do
    Req.Test.stub(Networth.Auth.OAuth, fn conn ->
      case conn.request_path do
        "/.well-known/openid-configuration" ->
          Req.Test.json(conn, %{
            issuer: @issuer,
            authorization_endpoint: "#{@issuer}/o/oauth2/v2/auth",
            token_endpoint: "https://oauth2.googleapis.com/token",
            jwks_uri: "https://www.googleapis.com/oauth2/v3/certs",
            id_token_signing_alg_values_supported: ["RS256"],
            token_endpoint_auth_methods_supported: ["client_secret_post"]
          })

        "/token" ->
          Req.Test.json(conn, %{
            access_token: "access",
            token_type: "Bearer",
            id_token: id_token(Process.get(__MODULE__, %{}))
          })

        "/oauth2/v3/certs" ->
          Req.Test.json(conn, %{keys: [jwk()]})

        "/login/oauth/access_token" ->
          Req.Test.json(conn, %{access_token: "access", token_type: "bearer"})

        "/user" ->
          Req.Test.json(conn, elem(Process.get({__MODULE__, :github}), 0))

        "/user/emails" ->
          Req.Test.json(conn, elem(Process.get({__MODULE__, :github}), 1))
      end
    end)
  end

  defp id_token(claims) do
    now = System.os_time(:second)

    payload =
      Map.merge(
        %{"iss" => @issuer, "aud" => "test-client", "iat" => now, "exp" => now + 600},
        claims
      )

    header = %{"alg" => "RS256", "typ" => "JWT", "kid" => "test"}
    signing_input = b64(Jason.encode!(header)) <> "." <> b64(Jason.encode!(payload))
    signature = :public_key.sign(signing_input, :sha256, key())
    signing_input <> "." <> b64(signature)
  end

  defp jwk do
    {:RSAPrivateKey, _, n, e, _, _, _, _, _, _, _} = key()

    %{
      kty: "RSA",
      kid: "test",
      alg: "RS256",
      use: "sig",
      n: b64(:binary.encode_unsigned(n)),
      e: b64(:binary.encode_unsigned(e))
    }
  end

  defp b64(data), do: Base.url_encode64(data, padding: false)
end
