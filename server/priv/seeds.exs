# Demo data for development: `mix db.seed`.
#
# Two users (demo@networth.local and partner@networth.local, password
# "demo-password"), a personal workspace with three months of operations,
# busy last days (several entries a day, sums and dollars on one day, a
# day with a single entry), debts with two people, recurring payments in
# every state (overdue, due today, amount to enter, later, automatic,
# already paid), a correction, a balance adjustment and budgets, and a
# family workspace shared by both. Everything goes through the core, like a
# real client. Running it again changes nothing.

alias Networth.{Accounts, Budgets, Categories, Ledger, People, Recurring, Tags, Users, Workspaces}

password = "demo-password"
ok! = fn {:ok, value} -> value end
iso = &Date.to_iso8601/1

seed = fn ->
  %{user: demo} =
    ok!.(
      Users.register(%{
        "email" => "demo@networth.local",
        "name" => "Demo",
        "password" => password
      })
    )

  personal =
    ok!.(
      Workspaces.create(demo.id, %{
        "name" => "Personal",
        "timezone" => "Asia/Tashkent",
        "language" => "en"
      })
    )

  %{user: partner} =
    ok!.(
      Users.register(%{
        "email" => "partner@networth.local",
        "name" => "Partner",
        "password" => password
      })
    )

  s = ok!.(Workspaces.authorize(demo.id, personal.id))
  today = Workspaces.today(s)
  start = today |> Date.beginning_of_month() |> Date.shift(month: -2)
  category = fn scope, name -> Enum.find(Categories.list(scope), &(&1.name == name)).id end

  account = fn scope, attrs ->
    ok!.(Accounts.create(scope, Map.put_new(attrs, "opened_on", iso.(start))))
  end

  cash =
    account.(s, %{
      "name" => "Наличные",
      "type" => "cash",
      "currency" => "UZS",
      "opening_balance" => "2000000"
    })

  card =
    account.(s, %{
      "name" => "Карта",
      "type" => "card",
      "currency" => "UZS",
      "opening_balance" => "15000000"
    })

  usd =
    account.(s, %{
      "name" => "Наличные USD",
      "type" => "cash",
      "currency" => "USD",
      "opening_balance" => "500"
    })

  credit =
    account.(s, %{
      "name" => "Кредитка",
      "type" => "credit_card",
      "currency" => "UZS",
      "opening_balance" => "1200000"
    })

  visa =
    account.(s, %{
      "name" => "Visa USD",
      "type" => "card",
      "currency" => "USD",
      "opening_balance" => "300"
    })

  sasha_person = ok!.(People.create(s, %{"name" => "Саша"}))
  sasha = account.(s, %{"type" => "person", "currency" => "UZS", "person_id" => sasha_person.id})

  food = category.(s, "Groceries")
  cafe = ok!.(Categories.create(s, %{"name" => "Cafe", "parent_id" => food})).id
  household = ok!.(Categories.create(s, %{"name" => "Household", "kind" => "expense"})).id
  ok!.(Categories.create(s, %{"name" => "Utilities", "kind" => "expense"}))
  friends = ok!.(Tags.create(s, %{"name" => "Друзья", "color" => "#f59e0b"})).id

  # Operations dated after today are skipped, so the current month is partial.
  post = fn scope, date, attrs ->
    if Date.compare(date, today) != :gt do
      ok!.(Ledger.create(scope, Map.put(attrs, "occurred_on", iso.(date))))
    end
  end

  for month <- 0..2 do
    day = &Date.add(Date.shift(start, month: month), &1 - 1)

    post.(s, day.(1), %{
      "type" => "expense",
      "account_id" => card.id,
      "amount" => "3000000",
      "category_id" => category.(s, "Housing"),
      "description" => "Аренда"
    })

    post.(s, day.(5), %{
      "type" => "income",
      "account_id" => card.id,
      "amount" => "15000000",
      "category_id" => category.(s, "Salary"),
      "description" => "Зарплата"
    })

    for d <- [3, 10, 17, 24] do
      post.(s, day.(d), %{
        "type" => "expense",
        "account_id" => cash.id,
        "amount" => "350000",
        "category_id" => food,
        "description" => "Продукты"
      })
    end

    for d <- [7, 21] do
      post.(s, day.(d), %{
        "type" => "expense",
        "account_id" => card.id,
        "amount" => "120000",
        "category_id" => category.(s, "Transport"),
        "description" => "Такси"
      })
    end

    post.(s, day.(12), %{
      "type" => "expense",
      "account_id" => card.id,
      "description" => "Чек из супермаркета",
      "lines" => [
        %{"amount" => "400000", "category_id" => food},
        %{"amount" => "150000", "category_id" => household}
      ]
    })

    post.(s, day.(14), %{
      "type" => "expense",
      "account_id" => cash.id,
      "amount" => "180000",
      "category_id" => cafe,
      "tag_ids" => [friends],
      "description" => "Ужин с друзьями"
    })

    post.(s, day.(18), %{
      "type" => "expense",
      "account_id" => credit.id,
      "amount" => "600000",
      "category_id" => category.(s, "Shopping"),
      "description" => "Кроссовки"
    })

    post.(s, day.(25), %{
      "type" => "transfer",
      "from_account_id" => card.id,
      "to_account_id" => credit.id,
      "amount" => "600000",
      "description" => "Погашение кредитки"
    })
  end

  post.(s, Date.add(start, 14), %{
    "type" => "exchange",
    "from_account_id" => usd.id,
    "from_amount" => "100",
    "to_account_id" => card.id,
    "to_amount" => "1270000",
    "fee" => "1",
    "fee_category_id" => category.(s, "Shopping"),
    "description" => "Обмен в банке"
  })

  post.(s, Date.add(start, 19), %{
    "type" => "transfer",
    "from_account_id" => cash.id,
    "to_account_id" => sasha.id,
    "amount" => "500000",
    "description" => "Дал в долг"
  })

  post.(s, Date.add(start, 40), %{
    "type" => "transfer",
    "from_account_id" => sasha.id,
    "to_account_id" => cash.id,
    "amount" => "200000",
    "description" => "Вернул часть"
  })

  typo =
    post.(s, Date.add(start, 8), %{
      "type" => "expense",
      "account_id" => card.id,
      "amount" => "1000000",
      "category_id" => category.(s, "Entertainment"),
      "description" => "Кино"
    })

  ok!.(
    Ledger.update(s, typo.id, %{
      "version" => typo.version,
      "type" => "expense",
      "account_id" => card.id,
      "amount" => "100000",
      "category_id" => category.(s, "Entertainment")
    })
  )

  # Forgot to record a few cash expenses: reconcile with the real balance.
  {:ok, %{balance: cash_balance}} = Accounts.get(s, cash.id)

  ok!.(
    Ledger.adjust_balance(s, cash.id, %{
      "balance" => Networth.Money.format(cash_balance - 3_700_000, "UZS")
    })
  )

  # The last days, counted from today, so the demo always looks current.
  recent = fn days_ago, attrs -> post.(s, Date.add(today, -days_ago), attrs) end

  expense = fn account, amount, category_name, description, extra ->
    Map.merge(
      %{
        "type" => "expense",
        "account_id" => account.id,
        "amount" => amount,
        "category_id" => category_name && category.(s, category_name),
        "description" => description
      },
      extra
    )
  end

  trip = ok!.(Tags.create(s, %{"name" => "Поездка", "color" => "#3b82f6"})).id

  recent.(0, expense.(cash, "30000", nil, "Кофе", %{"category_id" => cafe}))
  recent.(0, expense.(card, "120000", nil, "Обед", %{"category_id" => cafe}))
  recent.(0, expense.(card, "45000", "Transport", "Такси", %{}))
  hetzner = recent.(0, expense.(visa, "20", "Utilities", "Hetzner", %{}))
  google = recent.(0, expense.(visa, "2.99", "Entertainment", "Google One", %{}))
  recent.(0, expense.(card, "85000", "Transport", "Бензин", %{"tag_ids" => [trip]}))

  recent.(1, %{
    "type" => "expense",
    "account_id" => card.id,
    "description" => "Makro",
    "lines" => [
      %{"amount" => "260000", "category_id" => food},
      %{"amount" => "90000", "category_id" => household}
    ]
  })

  apple = recent.(1, expense.(visa, "9.99", "Entertainment", "Apple One", %{}))
  recent.(1, expense.(cash, "25000", "Transport", "Метро", %{}))

  recent.(2, expense.(card, "450000", "Shopping", "Книги", %{}))

  recent.(3, %{
    "type" => "income",
    "account_id" => visa.id,
    "amount" => "500",
    "category_id" => category.(s, "Salary"),
    "description" => "Фриланс"
  })

  recent.(3, expense.(visa, "12", "Groceries", "Обед в аэропорту", %{"tag_ids" => [trip]}))

  bobur_person = ok!.(People.create(s, %{"name" => "Бобур"}))

  bobur =
    account.(s, %{"type" => "person", "currency" => "USD", "person_id" => bobur_person.id})

  recent.(4, %{
    "type" => "transfer",
    "from_account_id" => bobur.id,
    "to_account_id" => usd.id,
    "amount" => "100",
    "description" => "Взял в долг"
  })

  # Recurring payments in every state the operations page shows.
  repeat = fn attrs -> ok!.(Recurring.create(s, attrs)) end

  monthly = fn tx, attrs ->
    repeat.(
      Map.merge(
        %{
          "type" => "expense",
          "account_id" => visa.id,
          "anchor_on" => iso.(tx.occurred_on),
          "transaction_id" => tx.id
        },
        attrs
      )
    )
  end

  monthly.(hetzner, %{"amount" => "20", "description" => "Hetzner", "auto" => true})
  monthly.(google, %{"amount" => "2.99", "description" => "Google One"})
  monthly.(apple, %{"amount" => "9.99", "description" => "Apple One"})

  repeat.(%{
    "type" => "expense",
    "account_id" => card.id,
    "amount" => "150000",
    "category_id" => category.(s, "Utilities"),
    "description" => "Интернет",
    "anchor_on" => iso.(Date.add(today, -5))
  })

  repeat.(%{
    "type" => "expense",
    "account_id" => card.id,
    "category_id" => category.(s, "Utilities"),
    "description" => "Коммуналка",
    "anchor_on" => iso.(today)
  })

  repeat.(%{
    "type" => "expense",
    "account_id" => visa.id,
    "amount" => "14.99",
    "category_id" => category.(s, "Entertainment"),
    "description" => "YouTube Premium",
    "anchor_on" => iso.(Date.add(today, 7))
  })

  repeat.(%{
    "type" => "income",
    "account_id" => card.id,
    "amount" => "15000000",
    "category_id" => category.(s, "Salary"),
    "description" => "Зарплата",
    "anchor_on" => iso.(start |> Date.shift(month: 3) |> Date.add(4))
  })

  for {name, amount} <- [{"Groceries", "2000000"}, {"Transport", "500000"}] do
    ok!.(
      Budgets.set(s, %{
        "category_id" => category.(s, name),
        "currency" => "UZS",
        "amount" => amount,
        "month" => Calendar.strftime(start, "%Y-%m")
      })
    )
  end

  family = ok!.(Workspaces.create(demo.id, %{"name" => "Семья", "timezone" => "Asia/Tashkent"}))
  f = ok!.(Workspaces.authorize(demo.id, family.id))
  invitation = ok!.(Workspaces.invite(f, %{"email" => partner.email}))
  ok!.(Workspaces.accept_invitation(partner, invitation.id))
  pf = ok!.(Workspaces.authorize(partner.id, family.id))

  shared =
    account.(f, %{
      "name" => "Общая карта",
      "type" => "card",
      "currency" => "UZS",
      "opening_balance" => "3000000"
    })

  post.(pf, Date.add(today, -1), %{
    "type" => "expense",
    "account_id" => shared.id,
    "amount" => "450000",
    "category_id" => category.(pf, "Groceries"),
    "description" => "Продукты на неделю"
  })

  IO.puts("Seeded: demo@networth.local and partner@networth.local, password #{password}")
end

case Users.authenticate("demo@networth.local", password) do
  {:ok, _} -> IO.puts("Demo data already present, nothing to do")
  {:error, :invalid_credentials} -> seed.()
end
