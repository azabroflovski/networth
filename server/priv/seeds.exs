# Demo data for development: `mix db.seed`.
#
# Two users (demo@networth.local and partner@networth.local, password
# "demo-password", set as one would in the app), in Russian. A personal
# workspace with a year of life, so every page has something to tell: a
# salary raised half a year ago, rent and bills (more in winter), groceries,
# cafes and taxis that differ month to month, a deposit topped up monthly
# with interest, freelance in dollars and an exchange, a holiday with its
# tag, clothes on a credit card paid off, a gadget and a course; the current
# month runs over the groceries limit and spends more on cafes than the
# month before. Debts with two people, recurring payments in every state
# (overdue, due today, amount to enter, later, automatic, already paid), a
# correction, a balance adjustment and budgets; busy last days, with a
# purchase on the credit card not paid off yet. A family
# workspace shared by both. Everything goes through the core, like a real
# client. Running it again changes nothing.

alias Networth.{
  Accounts,
  Auth,
  Budgets,
  Categories,
  Ledger,
  People,
  Recurring,
  Tags,
  Users,
  Workspaces
}

password = "demo-password"
ok! = fn {:ok, value} -> value end
iso = &Date.to_iso8601/1

user! = fn email, name ->
  user = ok!.(Users.create(%{"email" => email, "name" => name, "language" => "ru"}))
  :ok = Auth.set_password(user, nil, %{"password" => password})
  user
end

# Amounts that differ month to month, the same on every run: `base` plus up
# to eight `step`s, by the month and the day.
vary = fn base, step, k -> base + rem(k * 7919, 9) * step end

seed = fn ->
  demo = user!.("demo@networth.local", "Алексей")
  partner = user!.("partner@networth.local", "Мария")

  personal =
    ok!.(
      Workspaces.create(demo.id, %{
        "name" => "Личное",
        "timezone" => "Asia/Tashkent",
        "base_currency" => "UZS",
        "language" => "ru"
      })
    )

  s = ok!.(Workspaces.authorize(demo.id, personal.id))
  today = Workspaces.today(s)
  start = today |> Date.beginning_of_month() |> Date.shift(month: -11)

  # A category by kind and name (gifts are both spent and received).
  category = fn scope, kind, name ->
    Enum.find(Categories.list(scope), &(&1.kind == kind and &1.name == name)).id
  end

  spent = &category.(s, "expense", &1)
  got = &category.(s, "income", &1)

  account = fn scope, attrs ->
    ok!.(Accounts.create(scope, Map.put_new(attrs, "opened_on", iso.(start))))
  end

  cash =
    account.(s, %{
      "name" => "Наличные",
      "type" => "cash",
      "currency" => "UZS",
      "opening_balance" => "1500000"
    })

  card =
    account.(s, %{
      "name" => "Карта",
      "type" => "card",
      "currency" => "UZS",
      "opening_balance" => "8000000"
    })

  deposit =
    account.(s, %{
      "name" => "Вклад",
      "type" => "deposit",
      "currency" => "UZS",
      "opening_balance" => "20000000"
    })

  usd =
    account.(s, %{
      "name" => "Наличные",
      "type" => "cash",
      "currency" => "USD",
      "opening_balance" => "800"
    })

  visa =
    account.(s, %{
      "name" => "Visa",
      "type" => "card",
      "currency" => "USD",
      "opening_balance" => "400"
    })

  credit =
    account.(s, %{
      "name" => "Кредитка",
      "type" => "credit_card",
      "currency" => "UZS",
      "opening_balance" => "0"
    })

  friends = ok!.(Tags.create(s, %{"name" => "Друзья", "color" => "#f59e0b"})).id
  trip = ok!.(Tags.create(s, %{"name" => "Отпуск", "color" => "#3b82f6"})).id

  # Operations dated after today are skipped, so the current month is partial;
  # none before the accounts were opened.
  post = fn scope, date, attrs ->
    if Date.compare(date, today) != :gt and Date.compare(date, start) != :lt do
      ok!.(Ledger.create(scope, Map.put(attrs, "occurred_on", iso.(date))))
    end
  end

  expense = fn date, account, amount, category_id, description, extra ->
    post.(
      s,
      date,
      Map.merge(
        %{
          "type" => "expense",
          "account_id" => account.id,
          "amount" => to_string(amount),
          "category_id" => category_id,
          "description" => description
        },
        extra
      )
    )
  end

  income = fn date, account, amount, category_id, description ->
    post.(s, date, %{
      "type" => "income",
      "account_id" => account.id,
      "amount" => to_string(amount),
      "category_id" => category_id,
      "description" => description
    })
  end

  transfer = fn date, from, to, amount, description ->
    post.(s, date, %{
      "type" => "transfer",
      "from_account_id" => from.id,
      "to_account_id" => to.id,
      "amount" => to_string(amount),
      "description" => description
    })
  end

  # The same day of earlier months, for what repeats on a day of its own.
  months_before = fn date, k -> Date.shift(date, month: -k) end

  rents =
    for m <- 0..11 do
      day = &Date.add(Date.shift(start, month: m), &1 - 1)

      rent = expense.(day.(1), card, 3_000_000, spent.("Аренда"), "Аренда", %{})

      income.(
        day.(5),
        card,
        if(m < 6, do: 15_000_000, else: 18_000_000),
        got.("Зарплата"),
        "Зарплата"
      )

      transfer.(day.(2), card, cash, 1_000_000, "Снял наличные")
      transfer.(day.(6), card, deposit, 6_000_000, "Откладываю")

      income.(
        day.(28),
        deposit,
        180_000 + m * 25_000,
        got.("Проценты и дивиденды"),
        "Проценты по вкладу"
      )

      # Groceries every week, from cash and the card in turn.
      for {d, from} <- [{3, cash}, {10, card}, {17, cash}, {24, card}] do
        expense.(
          day.(d),
          from,
          vary.(300_000, 20_000, m * 31 + d),
          spent.("Продукты"),
          "Продукты",
          %{}
        )
      end

      for {d, extra} <- [{8, %{}}, {15, %{"tag_ids" => [friends]}}, {22, %{}}] do
        what = if extra == %{}, do: "Обед", else: "Ужин с друзьями"

        expense.(
          day.(d),
          card,
          vary.(90_000, 25_000, m * 17 + d),
          spent.("Кафе и рестораны"),
          what,
          extra
        )
      end

      for d <- [4, 11, 19, 26] do
        expense.(day.(d), card, vary.(30_000, 6_000, m + d), spent.("Такси"), "Такси", %{})
      end

      expense.(day.(9), cash, 50_000, spent.("Общественный"), "Метро, проездной", %{})

      if rem(m, 2) == 1,
        do: expense.(day.(13), cash, vary.(80_000, 15_000, m), spent.("Аптека"), "Аптека", %{})

      # Clothes now and then, on the credit card, paid off the same month.
      if rem(m, 3) == 0 do
        amount = vary.(600_000, 80_000, m)
        expense.(day.(18), credit, amount, spent.("Одежда"), "Одежда", %{})
        transfer.(day.(25), card, credit, amount, "Погашение кредитки")
      end

      if m in [2, 5, 8, 10],
        do: income.(day.(12), visa, vary.(400, 50, m), got.("Подработка"), "Фриланс")

      rent
    end

  # What repeats on its own day: the bills and subscriptions of the earlier
  # months, on the days their recurring payments now keep.
  internet_day = Date.add(today, -5)
  youtube_day = Date.add(today, 7)

  for k <- 1..11 do
    bills = months_before.(today, k)
    winter = bills.month in [11, 12, 1, 2]
    bills_amount = vary.(if(winter, do: 750_000, else: 380_000), 30_000, k)
    expense.(bills, card, bills_amount, spent.("Коммунальные"), "Коммуналка", %{})

    expense.(
      months_before.(internet_day, k),
      card,
      150_000,
      spent.("Интернет и связь"),
      "Интернет",
      %{}
    )

    expense.(
      months_before.(youtube_day, k),
      visa,
      "14.99",
      spent.("Подписки"),
      "YouTube Premium",
      %{}
    )

    expense.(months_before.(today, k), visa, "20", spent.("Подписки"), "Hetzner", %{})
    expense.(months_before.(today, k), visa, "2.99", spent.("Подписки"), "Google One", %{})

    expense.(
      months_before.(Date.add(today, -1), k),
      visa,
      "9.99",
      spent.("Подписки"),
      "Apple One",
      %{}
    )
  end

  # The year's bigger moments.
  at = fn m, d -> Date.add(Date.shift(start, month: m), d - 1) end

  expense.(at.(1, 14), card, 800_000, spent.("Подарки"), "Подарок маме", %{})
  expense.(at.(4, 10), card, 1_200_000, spent.("Образование"), "Курс английского", %{})
  expense.(at.(9, 16), credit, 2_400_000, spent.("Техника"), "Наушники", %{})
  transfer.(at.(9, 25), card, credit, 2_400_000, "Погашение кредитки")

  post.(s, at.(3, 14), %{
    "type" => "exchange",
    "from_account_id" => usd.id,
    "from_amount" => "200",
    "to_account_id" => card.id,
    "to_amount" => "2540000",
    "fee" => "1",
    "fee_category_id" => spent.("Покупки"),
    "description" => "Обмен в банке"
  })

  post.(s, at.(9, 3), %{
    "type" => "exchange",
    "from_account_id" => visa.id,
    "from_amount" => "300",
    "to_account_id" => card.id,
    "to_amount" => "3810000",
    "description" => "Обмен в приложении банка"
  })

  # A summer holiday: tickets, a hotel in dollars, meals, all tagged.
  holiday = %{"tag_ids" => [trip]}
  expense.(at.(7, 3), card, 4_600_000, spent.("Путешествия"), "Билеты в Стамбул", holiday)
  expense.(at.(7, 10), visa, "380", spent.("Путешествия"), "Отель", holiday)
  expense.(at.(7, 11), usd, "45", spent.("Кафе и рестораны"), "Ужин", holiday)
  expense.(at.(7, 12), usd, "60", spent.("Покупки"), "Сувениры", holiday)

  sasha = ok!.(People.create(s, %{"name" => "Саша"}))
  sasha_uzs = account.(s, %{"type" => "person", "currency" => "UZS", "person_id" => sasha.id})
  transfer.(at.(9, 20), cash, sasha_uzs, 500_000, "До зарплаты")
  transfer.(at.(10, 10), sasha_uzs, cash, 200_000, "Часть долга")

  # Recorded wrong, then fixed: the operation's history shows both.
  typo = expense.(at.(10, 8), card, 1_000_000, spent.("Развлечения"), "Кино", %{})

  ok!.(
    Ledger.update(s, typo.id, %{
      "version" => typo.version,
      "type" => "expense",
      "account_id" => card.id,
      "amount" => "100000",
      "category_id" => spent.("Развлечения")
    })
  )

  # Forgot to record a few cash expenses: the balance set to the real one.
  {:ok, %{balance: cash_balance}} = Accounts.get(s, cash.id)

  ok!.(
    Ledger.set_balance(s, cash.id, %{
      "balance" => Networth.Money.format(cash_balance - 40_000_000, "UZS")
    })
  )

  # The last days, counted from today, so the demo always looks current:
  # several entries a day, sums and dollars on one day.
  recent = fn days_ago, account, amount, category_id, description, extra ->
    expense.(Date.add(today, -days_ago), account, amount, category_id, description, extra)
  end

  recent.(0, cash, 30_000, spent.("Кафе и рестораны"), "Кофе", %{})
  recent.(0, card, 145_000, spent.("Кафе и рестораны"), "Обед", %{})
  recent.(0, card, 45_000, spent.("Такси"), "Такси", %{})
  recent.(0, card, 260_000, spent.("Топливо"), "Бензин", %{})
  hetzner = recent.(0, visa, "20", spent.("Подписки"), "Hetzner", %{})
  google = recent.(0, visa, "2.99", spent.("Подписки"), "Google One", %{})

  post.(s, Date.add(today, -1), %{
    "type" => "expense",
    "account_id" => card.id,
    "description" => "Makro",
    "lines" => [
      %{"amount" => "460000", "category_id" => spent.("Продукты")},
      %{"amount" => "90000", "category_id" => spent.("Для дома")}
    ]
  })

  apple = recent.(1, visa, "9.99", spent.("Подписки"), "Apple One", %{})

  recent.(1, card, 320_000, spent.("Кафе и рестораны"), "Ужин в Плов-центре", %{
    "tag_ids" => [friends]
  })

  recent.(2, card, 450_000, spent.("Развлечения"), "Книги", %{})
  recent.(2, cash, 25_000, spent.("Общественный"), "Метро", %{})
  recent.(2, credit, 890_000, spent.("Одежда"), "Кроссовки", %{})
  recent.(3, card, 280_000, spent.("Кафе и рестораны"), "Бранч", %{})
  recent.(3, visa, "12", spent.("Кафе и рестораны"), "Обед в аэропорту", %{})

  bobur = ok!.(People.create(s, %{"name" => "Бобур"}))
  bobur_usd = account.(s, %{"type" => "person", "currency" => "USD", "person_id" => bobur.id})
  transfer.(Date.add(today, -4), bobur_usd, usd, 100, "На билеты")

  # Recurring payments in every state the pages show.
  repeat = fn attrs -> ok!.(Recurring.create(s, attrs)) end

  paid = fn tx, attrs ->
    repeat.(
      Map.merge(
        %{
          "type" => "expense",
          "account_id" => visa.id,
          "category_id" => spent.("Подписки"),
          "anchor_on" => iso.(tx.occurred_on),
          "transaction_id" => tx.id
        },
        attrs
      )
    )
  end

  paid.(hetzner, %{"amount" => "20", "description" => "Hetzner", "auto" => true})
  paid.(google, %{"amount" => "2.99", "description" => "Google One"})
  paid.(apple, %{"amount" => "9.99", "description" => "Apple One"})

  paid.(List.last(rents), %{
    "account_id" => card.id,
    "amount" => "3000000",
    "category_id" => spent.("Аренда"),
    "description" => "Аренда"
  })

  repeat.(%{
    "type" => "expense",
    "account_id" => card.id,
    "amount" => "150000",
    "category_id" => spent.("Интернет и связь"),
    "description" => "Интернет",
    "anchor_on" => iso.(internet_day)
  })

  repeat.(%{
    "type" => "expense",
    "account_id" => card.id,
    "category_id" => spent.("Коммунальные"),
    "description" => "Коммуналка",
    "anchor_on" => iso.(today)
  })

  repeat.(%{
    "type" => "expense",
    "account_id" => visa.id,
    "amount" => "14.99",
    "category_id" => spent.("Подписки"),
    "description" => "YouTube Premium",
    "anchor_on" => iso.(youtube_day)
  })

  repeat.(%{
    "type" => "income",
    "account_id" => card.id,
    "amount" => "18000000",
    "category_id" => got.("Зарплата"),
    "description" => "Зарплата",
    "anchor_on" => iso.(today |> Date.beginning_of_month() |> Date.shift(month: 1) |> Date.add(4))
  })

  for {name, amount} <- [
        {"Продукты", "1400000"},
        {"Кафе и рестораны", "1000000"},
        {"Транспорт", "600000"}
      ] do
    ok!.(
      Budgets.set(s, %{
        "category_id" => spent.(name),
        "currency" => "UZS",
        "amount" => amount,
        "month" => Calendar.strftime(start, "%Y-%m")
      })
    )
  end

  family =
    ok!.(
      Workspaces.create(demo.id, %{
        "name" => "Семья",
        "timezone" => "Asia/Tashkent",
        "base_currency" => "UZS",
        "language" => "ru"
      })
    )

  f = ok!.(Workspaces.authorize(demo.id, family.id))
  invitation = ok!.(Workspaces.invite(f, %{"email" => partner.email}))
  ok!.(Workspaces.accept_invitation(partner, invitation.id))
  pf = ok!.(Workspaces.authorize(partner.id, family.id))

  shared =
    account.(f, %{
      "name" => "Общая карта",
      "type" => "card",
      "currency" => "UZS",
      "opening_balance" => "3000000",
      "opened_on" => iso.(Date.add(today, -30))
    })

  for {days_ago, amount, what} <- [
        {1, "450000", "Продукты на неделю"},
        {8, "380000", "Продукты на неделю"},
        {15, "520000", "Продукты на неделю"}
      ] do
    post.(pf, Date.add(today, -days_ago), %{
      "type" => "expense",
      "account_id" => shared.id,
      "amount" => amount,
      "category_id" => category.(pf, "expense", "Продукты"),
      "description" => what
    })
  end

  IO.puts("Seeded: demo@networth.local and partner@networth.local, password #{password}")
end

case Auth.authenticate("demo@networth.local", password) do
  {:ok, _} -> IO.puts("Demo data already present, nothing to do")
  {:error, :invalid_credentials} -> seed.()
end
