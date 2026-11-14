defmodule Networth.Auth.IdentitiesTest do
  use Networth.DataCase

  defp claims(fill),
    do:
      Map.merge(%{subject: "g-1", email: "aza@test.com", email_verified: true, name: "Аза"}, fill)

  defp google(fill \\ %{}, opts \\ []),
    do:
      Auth.sign_in_with_identity(
        "google",
        claims(fill),
        Keyword.put_new(opts, :trusts_email, true)
      )

  test "a trusted, verified email of nobody is a new person, with it proved" do
    assert {:ok, %{user: user, created: true}} = google()
    assert {user.email, user.name, user.has_password} == {"aza@test.com", "Аза", false}
    assert [%{provider: "google", subject: "g-1"}] = Auth.list_identities(user)
    assert Workspaces.list_for_user(user.id) == []
  end

  test "the same subject is the same person, whatever its email is now" do
    {:ok, %{user: first}} = google()

    assert {:ok, %{user: again, created: false}} =
             google(%{email: "new@test.com", email_verified: false})

    assert again.id == first.id
    assert [%{email: "new@test.com", email_verified: false}] = Auth.list_identities(first)
  end

  test "a trusted, verified email of an account links to it" do
    %{user: user} = register!("Aza@Test.com")

    assert {:ok, %{user: linked, created: false}} = google(%{email: "AZA@test.com"})
    assert linked.id == user.id

    # Another provider, the same email: the same person again.
    assert {:ok, %{user: %{id: id}}} =
             Auth.sign_in_with_identity("discord", claims(%{subject: "d-9"}), trusts_email: true)

    assert id == user.id
    assert user |> Auth.list_identities() |> Enum.map(& &1.provider) == ["google", "discord"]
  end

  test "an unverified email, or one of a provider not trusted, is proved by a code first" do
    %{user: user} = register!("aza@test.com")

    assert {:error, :email_unconfirmed} = google(%{email_verified: false})
    assert {:error, :email_unconfirmed} = google(%{}, trusts_email: false)
    assert {:error, :email_unconfirmed} = google(%{email: nil})
    assert Auth.list_identities(user) == []
    assert %{n: 1} = DB.one("SELECT count(*) AS n FROM users")
  end

  test "signed in, a provider links to that person, once, and only to them" do
    %{user: me} = register!("me@test.com")
    %{user: other} = register!("other@test.com")

    # Linked from the profile: no email needed to match.
    assert {:ok, %{user: %{id: id}}} =
             google(%{email: "elsewhere@test.com", email_verified: false}, user: me)

    assert id == me.id
    assert {:error, :provider_linked} = google(%{subject: "g-2"}, user: me)
    assert {:error, :identity_taken} = google(%{}, user: other)
  end

  test "a provider is unlinked by its person only; the code stays a way in" do
    {:ok, %{user: user}} = google()
    %{user: other} = register!()
    [identity] = Auth.list_identities(user)

    assert {:error, :not_found} = Auth.unlink_identity(other, identity.id)
    assert :ok = Auth.unlink_identity(user, identity.id)
    assert Auth.list_identities(user) == []
    assert {:error, :not_found} = Auth.unlink_identity(user, "nope")
  end
end
