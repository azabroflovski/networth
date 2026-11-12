defmodule Networth.Ledger.EditingTest do
  use Networth.DataCase

  setup :ledger_setup

  defp events(scope, tx_id) do
    {:ok, %{events: events}} = Networth.Activity.list(scope, %{"subject_id" => tx_id})
    Enum.reverse(events)
  end

  setup %{scope: scope, cash: cash} do
    %{
      tx:
        post!(scope, %{
          "type" => "expense",
          "account_id" => cash.id,
          "amount" => "10",
          "category_id" => category_id(scope, "Food"),
          "description" => "Prodcuts"
        })
    }
  end

  describe "update/3" do
    test "description, date and tags change in place; the event keeps both values",
         %{scope: scope, user: user, tx: tx} do
      {:ok, tag} = Tags.create(scope, %{"name" => "Home"})

      assert {:ok, updated} =
               Ledger.update(scope, tx.id, %{
                 "version" => tx.version,
                 "description" => "Products",
                 "occurred_on" => "2026-01-02",
                 "tag_ids" => [tag.id]
               })

      assert {updated.description, updated.occurred_on, updated.tag_ids} ==
               {"Products", ~D[2026-01-02], [tag.id]}

      assert updated.version == tx.version + 1
      assert updated.entries == tx.entries

      assert [%{action: "transaction.created"}, event] = events(scope, tx.id)
      assert event.action == "transaction.updated"
      assert event.actor_id == user.id
      assert event.changes["description"] == ["Prodcuts", "Products"]
      assert event.changes["occurred_on"] == [Date.to_iso8601(tx.occurred_on), "2026-01-02"]
      assert event.changes["tag_ids"] == [[], [tag.id]]
      refute Map.has_key?(event.changes, "amounts")
    end

    test "an unchanged edit writes nothing", %{scope: scope, tx: tx} do
      assert {:ok, ^tx} =
               Ledger.update(scope, tx.id, %{"version" => tx.version, "description" => "Prodcuts"})

      assert [%{action: "transaction.created"}] = events(scope, tx.id)
    end

    test "with type the money is replaced, the type may change and balances follow",
         %{scope: scope, cash: cash, card: card, tx: tx} do
      assert {:ok, updated} =
               Ledger.update(scope, tx.id, %{
                 "version" => tx.version,
                 "type" => "transfer",
                 "from_account_id" => cash.id,
                 "to_account_id" => card.id,
                 "amount" => "25"
               })

      assert updated.type == "transfer"
      assert updated.description == "Prodcuts"
      assert balance(scope, cash.id) == 100_000_000 - 2_500
      assert balance(scope, card.id) == 2_500

      assert [_, %{changes: changes}] = events(scope, tx.id)
      assert changes["type"] == ["expense", "transfer"]
      assert [[%{"amount" => "-10.00"}], [_, _]] = changes["amounts"]
    end

    test "requires the current version", %{scope: scope, tx: tx} do
      assert {:error, {:invalid, %{"version" => %{code: :required}}}} =
               Ledger.update(scope, tx.id, %{"description" => "x"})

      {:ok, _} = Ledger.update(scope, tx.id, %{"version" => tx.version, "description" => "x"})

      assert {:error, :stale} =
               Ledger.update(scope, tx.id, %{"version" => tx.version, "description" => "y"})

      assert {:ok, %{description: "x"}} = Ledger.get(scope, tx.id)
    end

    test "money fields need the type", %{scope: scope, tx: tx} do
      assert {:error, {:invalid, %{"amount" => %{code: :requires_type}}}} =
               Ledger.update(scope, tx.id, %{"version" => tx.version, "amount" => "5"})
    end

    test "archived accounts may stay but not be newly chosen", %{scope: scope, cash: cash, tx: tx} do
      {:ok, _} = Accounts.update(scope, cash.id, %{"archived" => true})

      {:ok, old} =
        Accounts.create(scope, %{"name" => "Old", "type" => "cash", "currency" => "UZS"})

      {:ok, _} = Accounts.update(scope, old.id, %{"archived" => true})

      expense = fn account_id ->
        %{
          "version" => tx.version,
          "type" => "expense",
          "account_id" => account_id,
          "amount" => "12"
        }
      end

      assert {:error, {:invalid, %{"account_id" => %{code: :archived}}}} =
               Ledger.update(scope, tx.id, expense.(old.id))

      assert {:ok, %{entries: entries}} = Ledger.update(scope, tx.id, expense.(cash.id))
      assert Enum.any?(entries, &(&1.account_id == cash.id and &1.amount == -1_200))
    end

    test "opening balances keep their money", %{scope: scope, cash: cash} do
      {:ok, %{transactions: [opening]}} =
        Ledger.list(scope, %{"type" => "opening_balance", "account_id" => cash.id})

      assert {:error, {:invalid, %{"type" => %{code: :immutable}}}} =
               Ledger.update(scope, opening.id, %{
                 "version" => opening.version,
                 "type" => "expense",
                 "account_id" => cash.id,
                 "amount" => "1"
               })

      assert {:ok, %{description: "Start"}} =
               Ledger.update(scope, opening.id, %{
                 "version" => opening.version,
                 "description" => "Start"
               })
    end

    test "any member can edit; the event names them", %{scope: scope, tx: tx} do
      member = register!("member@example.com")
      {:ok, invitation} = Workspaces.invite(scope, %{"email" => "member@example.com"})
      {:ok, _} = Workspaces.accept_invitation(member.user, invitation.id)
      {:ok, member_scope} = Workspaces.authorize(member.user.id, scope.workspace_id)

      assert {:ok, _} =
               Ledger.update(member_scope, tx.id, %{
                 "version" => tx.version,
                 "description" => "Groceries"
               })

      assert [_, %{actor_id: by}] = events(scope, tx.id)
      assert by == member.user.id
    end

    test "of concurrent edits of one version exactly one wins", %{scope: scope, tx: tx} do
      results =
        1..6
        |> Enum.map(fn i ->
          Task.async(fn ->
            Ledger.update(scope, tx.id, %{"version" => tx.version, "description" => "v#{i}"})
          end)
        end)
        |> Enum.map(&Task.await/1)

      assert Enum.count(results, &match?({:ok, _}, &1)) == 1
      assert Enum.count(results, &(&1 == {:error, :stale})) == 5
      assert {:ok, %{version: version}} = Ledger.get(scope, tx.id)
      assert version == tx.version + 1
    end

    test "other workspaces cannot edit", %{tx: tx} do
      %{scope: other} = register!()

      assert Ledger.update(other, tx.id, %{"version" => tx.version, "description" => "x"}) ==
               {:error, :not_found}

      assert Ledger.delete(other, tx.id, %{"version" => tx.version}) == {:error, :not_found}
    end
  end

  describe "delete/3" do
    test "removes the operation; the event keeps a snapshot to restore it",
         %{scope: scope, cash: cash, tx: tx} do
      assert {:error, :stale} = Ledger.delete(scope, tx.id, %{"version" => tx.version + 1})
      assert :ok = Ledger.delete(scope, tx.id, %{"version" => tx.version})

      assert Ledger.get(scope, tx.id) == {:error, :not_found}
      assert balance(scope, cash.id) == 100_000_000

      assert [_, %{action: "transaction.deleted", data: data}] = events(scope, tx.id)
      assert data["description"] == "Prodcuts"
      assert length(data["entries"]) == 2
      assert [%{"amount" => "-10.00", "account_id" => account_id}] = data["amounts"]
      assert account_id == cash.id

      assert Ledger.delete(scope, tx.id, %{"version" => tx.version}) == {:error, :not_found}
    end
  end

  test "the activity log stays append-only", %{scope: scope, tx: tx} do
    {:ok, _} =
      Ledger.update(scope, tx.id, %{"version" => tx.version, "description" => "Products"})

    for sql <- [
          "UPDATE activity_log SET data = '{}' WHERE subject_id = $1",
          "DELETE FROM activity_log WHERE subject_id = $1"
        ] do
      assert {:error, %Postgrex.Error{postgres: %{message: message}}} = DB.query(sql, [tx.id])
      assert message =~ "append-only"
    end
  end
end
