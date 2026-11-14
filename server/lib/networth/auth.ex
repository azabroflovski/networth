defmodule Networth.Auth do
  @moduledoc """
  Signing in, and up: how a person proves they are who they say.

  A code sent to the email (`EmailCodes`) always works, and signing up is
  signing in with a code for a new email, with a name. A password is
  optional, set by the person (`Passwords`). A provider (Google, …) signs in
  through `OAuth` and is linked to the person by `Identities`, by the same
  rules for all. A signed-in device is a session (`Sessions`), which
  remembers how it signed in. Who the person is stays `Networth.Users`'.

  `device` is what is known of the client: `%{user_agent: ..., ip: ...}`.
  """

  alias Networth.Auth.{EmailCodes, Identities, OAuth, Passwords, Providers, Sessions}

  # A code sent to the email
  defdelegate send_code(params, client_ip), to: EmailCodes, as: :send
  defdelegate sign_in_with_code(params, device \\ %{}), to: EmailCodes, as: :sign_in

  # A password, if the person set one
  defdelegate login(email, password, client_ip, user_agent \\ nil), to: Passwords
  defdelegate authenticate(email, password), to: Passwords
  defdelegate set_password(user, keep_session, params), to: Passwords, as: :set
  defdelegate remove_password(user, keep_session), to: Passwords, as: :remove

  # Providers (Google, Apple, …)
  defdelegate providers(), to: Providers, as: :list
  defdelegate start_provider(name, opts), to: OAuth, as: :start
  defdelegate finish_provider(name, params, opts), to: OAuth, as: :finish
  defdelegate sign_in_with_identity(provider, claims, opts \\ []), to: Identities, as: :sign_in
  defdelegate list_identities(user), to: Identities, as: :list
  defdelegate unlink_identity(user, id), to: Identities, as: :unlink

  # Signed-in devices
  defdelegate create_session(user_id, method, device \\ %{}), to: Sessions, as: :create
  defdelegate get_session(token), to: Sessions, as: :get
  defdelegate list_sessions(user, current_id), to: Sessions, as: :list
  defdelegate end_session(user, id, current_id), to: Sessions, as: :end_one
  defdelegate end_other_sessions(user, current_id), to: Sessions, as: :end_others
  defdelegate delete_session(id), to: Sessions, as: :delete
  defdelegate delete_expired_sessions(), to: Sessions, as: :delete_expired
end
