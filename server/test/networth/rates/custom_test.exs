defmodule Networth.Rates.CustomTest do
  use Networth.DataCase

  alias Networth.Rates.Custom

  setup do
    %{scope: scope} = ctx = register!()
    Map.put(ctx, :today, Workspaces.today(scope))
  end

  defp rate(scope, from, to, on) do
    case Custom.rate(scope, from, to, on) do
      nil -> nil
      r -> {Decimal.to_float(Decimal.round(r.rate, 9)), r.on}
    end
  end

  defp rows, do: DB.one("SELECT count(*)::int AS n FROM custom_rates").n

  test "set from today as typed, read either way round; earlier days keep theirs", ctx do
    %{scope: s, today: today} = ctx
    :ok = Custom.set(s, %{"currency" => "usd", "quote" => "UZS", "rate" => "12700"})

    assert rate(s, "USD", "UZS", today) == {12_700.0, today}
    assert rate(s, "UZS", "USD", today) == {0.000078740, today}
    assert rate(s, "USD", "UZS", Date.add(today, -1)) == nil

    # Again today, the other way round: it replaces today's.
    :ok = Custom.set(s, %{"currency" => "UZS", "quote" => "USD", "rate" => "0.00008"})
    assert rows() == 1
    assert rate(s, "USD", "UZS", today) == {12_500.0, today}
  end

  test "a rate from an earlier day holds until cleared, then the sources' from today", ctx do
    %{scope: s, today: today} = ctx
    yesterday = Date.add(today, -1)

    DB.query!(
      "INSERT INTO custom_rates (workspace_id, currency, quote, starts_on, rate, created_by) VALUES ($1, 'USD', 'UZS', $2, 12600, $3)",
      [s.workspace_id, yesterday, s.user_id]
    )

    assert rate(s, "USD", "UZS", today) == {12_600.0, yesterday}

    :ok = Custom.clear(s, "USD", "UZS")
    assert rate(s, "USD", "UZS", today) == nil
    assert rate(s, "USD", "UZS", yesterday) == {12_600.0, yesterday}

    # Cleared the day it was set, nothing is left to keep.
    :ok = Custom.set(s, %{"currency" => "EUR", "quote" => "UZS", "rate" => "14000"})
    :ok = Custom.clear(s, "UZS", "EUR")
    assert rate(s, "EUR", "UZS", today) == nil
    assert DB.one("SELECT count(*)::int AS n FROM custom_rates WHERE currency = 'EUR'").n == 0
  end

  test "a rate is a positive decimal between two different currencies", %{scope: s} do
    invalid = fn params ->
      {:error, {:invalid, errors}} =
        Custom.set(s, Map.merge(%{"currency" => "USD", "quote" => "UZS"}, params))

      Map.new(errors, fn {field, %{code: code}} -> {field, code} end)
    end

    assert invalid.(%{"quote" => "USD", "rate" => "1"}) == %{"quote" => :same_as}
    assert invalid.(%{"quote" => "XYZ", "rate" => "1"}) == %{"quote" => :unsupported_currency}
    assert invalid.(%{"rate" => "0"}) == %{"rate" => :not_positive}
    assert invalid.(%{"rate" => "1.0000000000001"}) == %{"rate" => :too_precise}
    assert invalid.(%{"rate" => "abc"}) == %{"rate" => :invalid_amount}
    assert invalid.(%{}) == %{"rate" => :required}

    assert :ok =
             Custom.set(s, %{"currency" => "USD", "quote" => "UZS", "rate" => "1.500000000000000"})
  end

  test "another workspace's rates are not seen", %{scope: s, today: today} do
    :ok = Custom.set(s, %{"currency" => "USD", "quote" => "UZS", "rate" => "12700"})
    other = register!()
    assert Custom.rate(other.scope, "USD", "UZS", today) == nil
  end
end
