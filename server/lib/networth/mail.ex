defmodule Networth.Mail do
  @moduledoc """
  Mail to people. Until a mail service is set up a message is written to the
  log; in tests it is sent to the calling process as `{:mail, kind, to, data}`.
  """

  require Logger

  def login_code(email, code) do
    case Application.fetch_env!(:networth, :mail) do
      :test -> send(self(), {:mail, :login_code, email, code})
      :log -> Logger.info("Sign-in code for #{email}: #{code}")
    end

    :ok
  end
end
