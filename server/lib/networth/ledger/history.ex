defmodule Networth.Ledger.History do
  @moduledoc "Reading transactions: one by id, a filtered page and its totals, and the snapshot for the activity log."

  alias Networth.{DB, Money, Params, Rates, Scope, Workspaces}
  alias Networth.Ledger.{Debts, Entry, Exchange, Posting, Transaction}

  @select """
  SELECT t.id, t.workspace_id, t.type, t.occurred_on, t.description, t.version,
    t.idempotency_key, t.created_by, t.inserted_at, t.updated_at
  FROM transactions t
  """

  # By amount, operations go in blocks by currency (amounts in different
  # currencies do not compare), largest or smallest first within a block.
  @sorts ~w(date amount_desc amount_asc)
  @orders %{
    "date" => "t.occurred_on DESC, t.id DESC",
    "amount_desc" => "k.currency, k.size DESC, t.id DESC",
    "amount_asc" => "k.currency, k.size, t.id"
  }

  def get(%Scope{} = scope, id) do
    with id when is_binary(id) <- Params.cast_id(id),
         %{} = transaction <-
           DB.one(
             @select <> " WHERE t.id = $1 AND t.workspace_id = $2",
             [id, scope.workspace_id],
             Transaction
           ) do
      {:ok, transaction |> List.wrap() |> preload() |> hd()}
    else
      _ -> {:error, :not_found}
    end
  end

  # A category id, or "none": income or spending put in no category.
  defp category(%{"category_id" => "none"}), do: {:ok, :none}
  defp category(params), do: Params.id(params, "category_id")

  def list(%Scope{} = scope, params \\ %{}) do
    with {:ok, f} <-
           Params.all(
             filter_params(params) ++
               [
                 sort: Params.one_of(params, "sort", @sorts),
                 limit: Params.integer(params, "limit", 50, 1, 200),
                 cursor: decode_cursor(params["cursor"])
               ]
           ),
         sort = f.sort || "date",
         :ok <- cursor_fits(f.cursor, sort) do
      {conditions, args} =
        scope
        |> filter_conditions(f)
        |> DB.where(f.cursor, &after_cursor(sort, &1))

      # The amount key is the one row of `size` for every transaction.
      {key_sql, args} =
        if sort == "date",
          do: {"", args},
          else:
            {" CROSS JOIN LATERAL (#{size_sql("t.id", length(args) + 1)}) k",
             args ++ [f.account_id]}

      sql =
        @select <>
          key_sql <>
          " WHERE #{Enum.join(conditions, " AND ")}" <>
          " ORDER BY #{@orders[sort]} LIMIT $#{length(args) + 1}"

      # One extra row tells whether there is a next page.
      {page, rest} = sql |> DB.all(args ++ [f.limit + 1], Transaction) |> Enum.split(f.limit)
      next_cursor = if rest != [], do: encode_cursor(sort, List.last(page), f.account_id)

      {:ok, %{transactions: preload(page), next_cursor: next_cursor}}
    end
  end

  @doc """
  What the operations `list` would find, all of them, summed as the report
  sums: how many, and per currency what was spent and what came in (income
  and expense lines; transfers and corrections move nothing), and `total`,
  all of it estimated in the base currency, each day by its rate. With a
  category filter only that category's lines count, not the rest of a split
  receipt.
  """
  def totals(%Scope{} = scope, params \\ %{}) do
    with {:ok, f} <- Params.all(filter_params(params)) do
      {conditions, args} = filter_conditions(scope, f)
      matched = "SELECT t.id FROM transactions t WHERE #{Enum.join(conditions, " AND ")}"

      %{count: count} = DB.one("SELECT count(*) AS count FROM (#{matched}) m", args)

      {lines, line_args} =
        case f.category_id do
          nil ->
            {"", args}

          :none ->
            {" AND e.category_id IS NULL", args}

          id ->
            n = length(args) + 1

            {" AND e.category_id IN (SELECT id FROM categories WHERE id = $#{n} OR parent_id = $#{n})",
             args ++ [id]}
        end

      days =
        DB.all(
          """
          SELECT e.currency, t.occurred_on AS on,
            coalesce(sum(e.amount) FILTER (WHERE e.account_kind = 'expense'), 0)::bigint AS spent,
            coalesce(-sum(e.amount) FILTER (WHERE e.account_kind = 'income'), 0)::bigint AS received
          FROM ledger_entries e JOIN transactions t ON t.id = e.transaction_id
          WHERE e.transaction_id IN (#{matched})
            AND e.account_kind IN ('income', 'expense')#{lines}
          GROUP BY e.currency, t.occurred_on
          """,
          line_args
        )

      currencies =
        days
        |> sum_by_currency()
        |> Enum.reject(&(&1.spent == 0 and &1.received == 0))

      # All of it in the base currency, each day by its own rate.
      base = Workspaces.get(scope).base_currency

      total =
        Map.new([:spent, :received], fn key ->
          amounts =
            for d <- days, do: %{currency: d.currency, on: d.on, amount: Map.fetch!(d, key)}

          {key, Rates.convert_days(scope, amounts, base)}
        end)

      {:ok, %{count: count, currencies: currencies, total: total}}
    end
  end

  defp sum_by_currency(rows) do
    rows
    |> Enum.group_by(& &1.currency)
    |> Enum.map(fn {currency, rows} ->
      %{
        currency: currency,
        spent: rows |> Enum.map(& &1.spent) |> Enum.sum(),
        received: rows |> Enum.map(& &1.received) |> Enum.sum()
      }
    end)
    |> Enum.sort_by(& &1.currency)
  end

  defp filter_params(params) do
    [
      account_id: Params.id(params, "account_id"),
      person_id: Params.id(params, "person_id"),
      category_id: category(params),
      tag_id: Params.id(params, "tag_id"),
      q: Params.string(params, "q"),
      type:
        Params.one_of(
          params,
          "type",
          Posting.postable_types() ++ ~w(opening_balance adjustment debt)
        ),
      from: Params.date(params, "from", nil),
      to: Params.date(params, "to", nil)
    ]
  end

  # The WHERE conditions on `t` for the filters, with their arguments.
  defp filter_conditions(scope, f) do
    {["t.workspace_id = $1"], [scope.workspace_id]}
    |> DB.where(
      f.account_id,
      &"EXISTS (SELECT 1 FROM ledger_entries e WHERE e.transaction_id = t.id AND e.account_id = #{&1})"
    )
    |> DB.where(
      f.person_id,
      &"""
      EXISTS (SELECT 1 FROM ledger_entries e JOIN accounts a ON a.id = e.account_id
        WHERE e.transaction_id = t.id AND a.person_id = #{&1})
      """
    )
    |> DB.where(
      if(f.category_id != :none, do: f.category_id),
      &"""
      EXISTS (SELECT 1 FROM ledger_entries e WHERE e.transaction_id = t.id
        AND e.category_id IN (SELECT id FROM categories WHERE id = #{&1} OR parent_id = #{&1}))
      """
    )
    # Income or spending put in no category, to sort them out.
    |> DB.where(
      if(f.category_id == :none, do: ["income", "expense"]),
      &"""
      EXISTS (SELECT 1 FROM ledger_entries e WHERE e.transaction_id = t.id
        AND e.account_kind = ANY(#{&1}) AND e.category_id IS NULL)
      """
    )
    |> DB.where(
      f.tag_id,
      &"EXISTS (SELECT 1 FROM transaction_tags tt WHERE tt.transaction_id = t.id AND tt.tag_id = #{&1})"
    )
    # Text in the description or a category name; text that reads as an
    # amount ("30 000", "12,50") also finds operations of that amount.
    |> DB.where(
      f.q && {"%" <> escape_like(f.q) <> "%", amount_text(f.q)},
      fn [like, amount] ->
        """
        (#{fold("t.description")} LIKE #{fold(like)} OR EXISTS (SELECT 1 FROM ledger_entries e
          JOIN categories c ON c.id = e.category_id
          WHERE e.transaction_id = t.id AND #{fold("c.name")} LIKE #{fold(like)})
        OR EXISTS (SELECT 1 FROM ledger_entries e JOIN currencies cur ON cur.code = e.currency
          WHERE e.transaction_id = t.id
            AND abs(e.amount) = #{amount}::text::numeric * power(10::numeric, cur.exponent)))
        """
      end
    )
    |> DB.where(if(f.type != "debt", do: f.type), &"t.type = #{&1}")
    # Debts are everything with a person, a debt there already included:
    # its opening balance keeps its type, the filter goes by the account.
    |> DB.where(
      if(f.type == "debt", do: "person"),
      &"""
      EXISTS (SELECT 1 FROM ledger_entries e JOIN accounts a ON a.id = e.account_id
        WHERE e.transaction_id = t.id AND a.type = #{&1})
      """
    )
    |> DB.where(f.from, &"t.occurred_on >= #{&1}")
    |> DB.where(f.to, &"t.occurred_on <= #{&1}")
  end

  # Case is folded by Unicode rules whatever the database locale: under "C",
  # ILIKE and lower() leave Cyrillic as is.
  defp fold(sql), do: "casefold(#{sql} COLLATE pg_unicode_fast)"

  # The search text as a decimal amount, if it is one: spaces between
  # thousands dropped, a comma read as the point, a sign ignored.
  defp amount_text(q) do
    text = q |> String.replace(~r/[\s\x{00A0}\x{202F}]/u, "") |> String.replace(",", ".")
    text = String.trim_leading(text, "-") |> String.trim_leading("+")
    if text =~ ~r/^\d{1,15}(\.\d{1,4})?$/, do: text
  end

  # The search text is matched literally: % and _ are not wildcards here.
  defp escape_like(text), do: String.replace(text, ["\\", "%", "_"], &("\\" <> &1))

  # The amount an operation is sorted by: what left the account (or came in,
  # if nothing left), in the account filtered by, else in any own account.
  defp size_sql(transaction_id, account_param) do
    """
    SELECT e.currency, abs(e.amount) AS size FROM ledger_entries e
    JOIN accounts a ON a.id = e.account_id
    WHERE e.transaction_id = #{transaction_id} AND NOT a.system
      AND ($#{account_param}::uuid IS NULL OR e.account_id = $#{account_param}::uuid)
    ORDER BY e.amount, e.account_id LIMIT 1
    """
  end

  defp after_cursor("date", [date, id]), do: "(t.occurred_on, t.id) < (#{date}, #{id})"

  defp after_cursor(sort, [currency, size, id]) do
    op = if sort == "amount_desc", do: "<", else: ">"

    "(k.currency > #{currency} OR (k.currency = #{currency} AND (k.size, t.id) #{op} (#{size}, #{id})))"
  end

  defp cursor_fits(nil, _sort), do: :ok
  defp cursor_fits({_date, _id}, "date"), do: :ok
  defp cursor_fits({_currency, _size, _id}, sort) when sort != "date", do: :ok
  defp cursor_fits(_, _), do: Params.invalid("cursor", :invalid_cursor)

  defp encode_cursor("date", t, _account_id),
    do: Base.url_encode64("#{t.occurred_on}/#{t.id}", padding: false)

  defp encode_cursor(_amount, t, account_id) do
    %{currency: currency, size: size} = DB.one(size_sql("$1", 2), [t.id, account_id])
    Base.url_encode64("#{currency}/#{size}/#{t.id}", padding: false)
  end

  defp decode_cursor(nil), do: {:ok, nil}

  defp decode_cursor(cursor) do
    with true <- is_binary(cursor),
         {:ok, raw} <- Base.url_decode64(cursor, padding: false),
         {:ok, decoded} <- decode_parts(String.split(raw, "/")) do
      {:ok, decoded}
    else
      _ -> Params.invalid("cursor", :invalid_cursor)
    end
  end

  defp decode_parts([date, id]) do
    with {:ok, date} <- Date.from_iso8601(date),
         id when is_binary(id) <- Params.cast_id(id),
         do: {:ok, {date, id}}
  end

  defp decode_parts([currency, size, id]) do
    with {size, ""} <- Integer.parse(size),
         id when is_binary(id) <- Params.cast_id(id),
         do: {:ok, {currency, size, id}}
  end

  defp decode_parts(_), do: :error

  defp preload([]), do: []

  defp preload(transactions) do
    ids = Enum.map(transactions, & &1.id)

    entries =
      DB.all(
        """
        SELECT e.transaction_id, e.account_id, a.name AS account_name, a.type AS account_type,
          e.currency, e.amount, e.category_id
        FROM ledger_entries e JOIN accounts a ON a.id = e.account_id
        WHERE e.transaction_id = ANY($1) ORDER BY e.id
        """,
        [ids]
      )
      |> Enum.group_by(& &1.transaction_id, &struct!(Entry, Map.delete(&1, :transaction_id)))

    tags =
      DB.all(
        "SELECT transaction_id, tag_id FROM transaction_tags WHERE transaction_id = ANY($1) ORDER BY tag_id",
        [ids]
      )
      |> Enum.group_by(& &1.transaction_id, & &1.tag_id)

    exchanges =
      DB.all("SELECT * FROM exchanges WHERE transaction_id = ANY($1)", [ids])
      |> Map.new(
        &{&1.transaction_id, struct!(Exchange, Map.drop(&1, [:transaction_id, :workspace_id]))}
      )

    transactions =
      Enum.map(transactions, fn t ->
        Map.merge(t, %{
          entries: Map.get(entries, t.id, []),
          tag_ids: Map.get(tags, t.id, []),
          exchange: Map.get(exchanges, t.id)
        })
      end)

    debts = Debts.of(transactions)
    Enum.map(transactions, &%{&1 | debts: Map.get(debts, &1.id, [])})
  end

  @system_account_types ~w(income expense opening_balance exchange adjustment)

  @doc """
  What the activity log keeps about an operation: everything needed to show
  it and to restore it after deletion. Amounts are decimal strings with their
  currency; `lines` are the categorized income/expense lines.
  """
  def summary(transaction) do
    {user, lines} =
      Enum.split_with(transaction.entries, &(&1.account_type not in @system_account_types))

    %{
      "type" => transaction.type,
      "occurred_on" => Date.to_iso8601(transaction.occurred_on),
      "description" => transaction.description,
      "tag_ids" => transaction.tag_ids,
      "amounts" =>
        for e <- user do
          %{
            "account_id" => e.account_id,
            "account_name" => e.account_name,
            "currency" => e.currency,
            "amount" => Money.format(e.amount, e.currency)
          }
        end,
      "lines" =>
        for e <- lines, e.account_type in ~w(income expense) do
          %{
            "category_id" => e.category_id,
            "currency" => e.currency,
            "amount" => Money.format(e.amount, e.currency)
          }
        end
    }
  end

  @doc "The full operation for a deletion event: its summary plus every entry."
  def snapshot(transaction) do
    transaction
    |> summary()
    |> Map.put(
      "entries",
      for e <- transaction.entries do
        %{
          "account_id" => e.account_id,
          "account_type" => e.account_type,
          "currency" => e.currency,
          "amount" => Money.format(e.amount, e.currency),
          "category_id" => e.category_id
        }
      end
    )
    |> Map.put("created_by", transaction.created_by)
    |> Map.put("inserted_at", DateTime.to_iso8601(transaction.inserted_at))
  end
end
