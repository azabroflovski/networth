defmodule Networth.Rates.Custom do
  @moduledoc """
  A workspace's own rates (table `custom_rates`), over the sources'. One is
  set from today, kept the way round it was typed ("1 USD = 12700 UZS"
  stays that, never 0.0000787) so it reads back as typed, and holds until a
  later one; clearing it goes back to the sources' from today. Earlier days
  keep the rates they had. Both are in the activity log.
  """

  alias Networth.{Activity, DB, Params, Scope, Workspaces}
  alias Networth.Rates.Rate

  @max_decimals 12

  @doc "The workspace's own rate of one `from` in `to` on `on`, if one holds then."
  def rate(%Scope{} = scope, from, to, %Date{} = on) do
    row =
      DB.one(
        """
        SELECT currency, rate, starts_on FROM custom_rates
        WHERE workspace_id = $1 AND starts_on <= $4
          AND ((currency = $2 AND quote = $3) OR (currency = $3 AND quote = $2))
        ORDER BY starts_on DESC LIMIT 1
        """,
        [scope.workspace_id, from, to, on]
      )

    if row && row.rate do
      rate = %Rate{
        from: row.currency,
        to: other(row.currency, from, to),
        rate: row.rate,
        source: "custom",
        on: row.starts_on
      }

      if rate.from == from, do: rate, else: Rate.invert(rate)
    end
  end

  defp other(currency, from, to), do: if(currency == from, do: to, else: from)

  @doc """
  Sets the workspace's rate of a pair from today, as typed: one
  `"currency"` is worth `"rate"` (a decimal string) of `"quote"`.
  """
  def set(%Scope{} = scope, params) do
    with {:ok, %{currency: currency, against: against, rate: rate}} <-
           Params.all(
             currency: Params.currency(params, "currency"),
             against: Params.currency(params, "quote"),
             rate: positive_decimal(params, "rate")
           ),
         :ok <- different(currency, against) do
      today = Workspaces.today(scope)

      DB.transaction(fn ->
        old = rate(scope, currency, against, today)
        put(scope, currency, against, today, rate)

        unless old && Decimal.equal?(old.rate, rate) do
          Activity.record(scope, "rate.updated", "rate", nil,
            changes: %{"rate" => [old && Rate.plain(old.rate), Rate.plain(rate)]},
            data: %{"currency" => currency, "quote" => against}
          )
        end
      end)

      :ok
    end
  end

  @doc "From today, the pair's rate is the sources' again."
  def clear(%Scope{} = scope, currency, against) do
    today = Workspaces.today(scope)

    DB.transaction(fn ->
      if rate(scope, currency, against, today) do
        put(scope, currency, against, today, nil)

        # Set today and nothing before: no row is needed to clear it.
        unless rate(scope, currency, against, Date.add(today, -1)),
          do: delete(scope, currency, against, today)

        Activity.record(scope, "rate.cleared", "rate", nil,
          data: %{"currency" => currency, "quote" => against}
        )
      end
    end)

    :ok
  end

  # Today's row of the pair, whichever way round it was typed, replaced.
  defp put(scope, currency, against, day, rate) do
    delete(scope, currency, against, day)

    DB.query!(
      """
      INSERT INTO custom_rates (workspace_id, currency, quote, starts_on, rate, created_by)
      VALUES ($1, $2, $3, $4, $5, $6)
      """,
      [scope.workspace_id, currency, against, day, rate, scope.user_id]
    )
  end

  defp delete(scope, currency, against, day) do
    DB.query!(
      """
      DELETE FROM custom_rates WHERE workspace_id = $1 AND starts_on = $4
        AND ((currency = $2 AND quote = $3) OR (currency = $3 AND quote = $2))
      """,
      [scope.workspace_id, currency, against, day]
    )
  end

  defp different(same, same), do: Params.invalid("quote", :same_as, %{field: "currency"})
  defp different(_, _), do: :ok

  defp positive_decimal(params, key) do
    with value when is_binary(value) <- Map.get(params, key, :missing),
         {decimal, ""} <- Decimal.parse(String.trim(value)) do
      decimal = Decimal.normalize(decimal)

      cond do
        not Decimal.gt?(decimal, 0) ->
          Params.invalid(key, :not_positive)

        Decimal.gt?(decimal, Decimal.new("1e15")) ->
          Params.invalid(key, :too_large)

        -decimal.exp > @max_decimals ->
          Params.invalid(key, :too_precise, %{decimals: @max_decimals})

        true ->
          {:ok, decimal}
      end
    else
      :missing -> Params.invalid(key, :required)
      _ -> Params.invalid(key, :invalid_amount)
    end
  end
end
