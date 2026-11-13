defmodule Networth.Ledger.DebtsTest do
  use Networth.DataCase

  setup :ledger_setup

  defp give(scope, from, to, amount, date \\ "2026-10-10") do
    post!(scope, %{
      "type" => "transfer",
      "from_account_id" => from.id,
      "to_account_id" => to.id,
      "amount" => amount,
      "occurred_on" => date
    })
  end

  defp debt(scope, id) do
    {:ok, transaction} = Ledger.get(scope, id)
    [debt] = transaction.debts
    {debt.action, Networth.Money.format(debt.balance_after, debt.currency)}
  end

  test "money given or got is a loan or a repayment by who owed whom before it",
       %{scope: scope, cash: cash} do
    sasha = person!(scope, "Sasha")
    account = person_account!(scope, "UZS", sasha)

    lend = give(scope, cash, account, "100", "2026-10-01")
    get_back = give(scope, account, cash, "100", "2026-10-02")
    borrow = give(scope, account, cash, "50", "2026-10-03")
    repay = give(scope, cash, account, "20", "2026-10-04")
    more_borrowed = give(scope, account, cash, "10", "2026-10-05")
    give(scope, cash, account, "100", "2026-10-06")
    # Got more than they owed: still getting back, the balance before decides.
    past_zero = give(scope, account, cash, "90", "2026-10-07")

    assert debt(scope, lend.id) == {"lend", "100.00"}
    assert debt(scope, get_back.id) == {"get_back", "0.00"}
    assert debt(scope, borrow.id) == {"borrow", "-50.00"}
    assert debt(scope, repay.id) == {"repay", "-30.00"}
    assert debt(scope, more_borrowed.id) == {"borrow", "-40.00"}
    assert debt(scope, past_zero.id) == {"get_back", "-30.00"}

    {:ok, %{transactions: [latest | _]}} = Ledger.list(scope, %{"type" => "debt"})
    assert [%{person_id: person_id, person_name: "Sasha"}] = latest.debts
    assert person_id == sasha.id
  end

  test "an earlier operation added later changes what the later ones were",
       %{scope: scope, cash: cash} do
    account = person_account!(scope, "UZS")
    given = give(scope, cash, account, "100", "2026-10-05")
    assert debt(scope, given.id) == {"lend", "100.00"}

    give(scope, account, cash, "300", "2026-10-01")
    assert debt(scope, given.id) == {"repay", "-200.00"}
  end

  test "an opening debt and a forgiven one name themselves",
       %{scope: scope} do
    account = person_account!(scope, "UZS", nil, %{"opening_balance" => "-80"})
    {:ok, %{transactions: [opening]}} = Ledger.list(scope, %{"account_id" => account.id})
    assert debt(scope, opening.id) == {"opening", "-80.00"}

    forgiven =
      post!(scope, %{"type" => "income", "account_id" => account.id, "amount" => "30"})

    assert debt(scope, forgiven.id) == {"forgiven_me", "-50.00"}

    lent = person_account!(scope, "UZS", nil, %{"opening_balance" => "70"})

    written_off =
      post!(scope, %{"type" => "expense", "account_id" => lent.id, "amount" => "70"})

    assert debt(scope, written_off.id) == {"written_off", "0.00"}
  end

  test "an operation without a person has no debts", %{scope: scope, cash: cash} do
    expense = post!(scope, %{"type" => "expense", "account_id" => cash.id, "amount" => "5"})
    assert {:ok, %{debts: []}} = Ledger.get(scope, expense.id)
  end
end
