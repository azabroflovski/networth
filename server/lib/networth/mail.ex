defmodule Networth.Mail do
  @moduledoc """
  Mail to people, in their language (`en` or `ru`). Where it goes is
  `config :networth, :mail`: `{:resend, api_key, from}` sends it through
  Resend; `:log` writes it to the log (no mail service set up); `:test` sends
  it to the calling process as `{:mail, kind, to, data}`.
  """

  require Logger

  @languages ["en", "ru"]

  @doc "The languages mail is written in."
  def languages, do: @languages

  @doc "The sign-in code: `:ok`, or `{:error, :mail_failed}`."
  def login_code(email, code, language) do
    case Application.fetch_env!(:networth, :mail) do
      :test ->
        send(self(), {:mail, :login_code, email, code})
        :ok

      :log ->
        Logger.info("Sign-in code for #{email}: #{code}")
        :ok

      {:resend, api_key, from} ->
        {subject, text} = login_code_text(language, code)
        deliver(api_key, %{from: from, to: [email], subject: subject, text: text})
    end
  end

  defp login_code_text("ru", code) do
    {"#{code} — код для входа в networth",
     """
     Код для входа в networth: #{code}

     Он действует 10 минут. Если вы не входили, просто не обращайте внимания на это письмо.
     """}
  end

  defp login_code_text(_en, code) do
    {"#{code} is your networth sign-in code",
     """
     Your networth sign-in code: #{code}

     It is good for 10 minutes. If you did not try to sign in, ignore this email.
     """}
  end

  defp deliver(api_key, message) do
    options =
      [
        url: "https://api.resend.com/emails",
        auth: {:bearer, api_key},
        json: message,
        receive_timeout: 10_000,
        max_retries: 1
      ] ++ Application.get_env(:networth, :mail_req, [])

    case Req.post(options) do
      {:ok, %{status: status}} when status in 200..299 ->
        :ok

      {:ok, %{status: status, body: body}} ->
        Logger.error("Mail not sent: Resend answered #{status}: #{inspect(body)}")
        {:error, :mail_failed}

      {:error, error} ->
        Logger.error("Mail not sent: #{Exception.message(error)}")
        {:error, :mail_failed}
    end
  end
end
