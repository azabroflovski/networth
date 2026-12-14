# networth — сервер

JSON API на Elixir: Plug + Bandit, Postgrex и явный SQL, PostgreSQL 19, тесты ExUnit на реальной БД. Модель — [DOMAIN](../docs/DOMAIN.md), решения — [DECISIONS](../docs/DECISIONS.md), контракт API — [`openapi.json`](../docs/openapi.json).

Команды выполняются в `server/`. API вместе с клиентом проще поднять из корня: `bin/dev`.

## Запуск

```sh
docker compose up -d --wait   # PostgreSQL 19 из корня репозитория, если своей нет
mix deps.get
mix db.setup                  # создать БД и применить миграции
mix db.seed                   # демо-данные: demo@networth.local / demo-password («Войти с паролем»)
mix run --no-halt             # API на http://localhost:4000
```

| Переменная | Назначение | По умолчанию |
|---|---|---|
| `DATABASE_URL` | БД для dev/prod | dev: `postgres://postgres:postgres@localhost:5432/networth_dev`, prod: обязательна |
| `TEST_DATABASE_URL` | БД для тестов (отдельная, чтобы тесты с `TRUNCATE` не попали в рабочую) | `…/networth_test` |
| `HOST`, `PORT`, `POOL_SIZE` | адрес и порт HTTP, размер пула | `0.0.0.0`, `4000`, `10` |
| `PUBLIC_URL` | адрес приложения, куда провайдеры возвращают человека (`…/api/auth/<provider>/callback`) | dev: `http://localhost:5173`, prod: обязательна |
| `RESEND_API_KEY`, `MAIL_FROM` | ключ Resend и отправитель (домен подтверждается в Resend); без ключа письма пишутся в лог | —, `networth <onboarding@resend.dev>` |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`, `GITHUB_CLIENT_ID`, `GITHUB_CLIENT_SECRET` | ключи OAuth-клиентов Google и GitHub; без ключей провайдер выключен | — |

| Команда | Что делает |
|---|---|
| `mix db.setup` / `db.migrate` | создать БД, если нет, и применить новые миграции / только миграции |
| `mix db.reset` | удалить и создать заново, **данные dev-базы пропадут** (в prod запрещено) |
| `mix db.seed` | демо-данные через функции ядра, затем свои скрипты из `priv/local/*.exs` (вне git); повтор ничего не меняет |
| `mix test` | тесты на тестовой БД, последовательно, с очисткой таблиц |
| `mix jobs.run <вид> [json]` | выполнить фоновую задачу сейчас, через очередь, и показать итог (`mix jobs.run recurring.post`) |

**Миграции** — `priv/migrations/NNNN_name.sql`, каждая в одной транзакции, только вперёд. Пока нет пользователей, правятся на месте (`mix db.reset`; развёрнутые базы — `deploy/README.md`).

## Production

```sh
MIX_ENV=prod mix release
_build/prod/rel/networth/bin/networth eval "Networth.Release.migrate()"
_build/prod/rel/networth/bin/networth start
_build/prod/rel/networth/bin/networth eval 'Networth.Release.run_job("recurring.post")'  # задача вручную
_build/prod/rel/networth/bin/networth eval "Networth.Release.seed()"                     # демо-данные, как mix db.seed
```

Или `docker build -t networth .` (Debian slim). `GET /health` — 200 или 503 без БД. Каждый запрос пишется в лог с `request_id`, он же — в заголовке `x-request-id`.

## Код

Модуль контекста — публичный API; разросшийся модуль делит части по одноимённой папке. Тесты повторяют раскладку.

```
lib/networth/
  db.ex, db/            пул, запросы, транзакции, мигратор, uuid как строки
  params.ex, money.ex   проверка ввода, суммы
  scope.ex              %Scope{user_id, workspace_id, role}
  users.ex              люди: почта, имя, подтверждена ли почта, профиль
  auth.ex               вход и регистрация; части в auth/: email_codes.ex (код из письма), passwords.ex (необязательный пароль), identities.ex (провайдеры и правила связывания), providers.ex (какие провайдеры есть, assent), oauth.ex (уход к провайдеру и возврат), sessions.ex (устройства); rate_limit.ex — попытки входа и отправки кодов; mail.ex — письма через Resend или в лог
  workspaces.ex, workspaces/   workspace, участники, приглашения, удаление
  accounts.ex           счета, системные счета, балансы
  people.ex             люди и их счета-долги
  ledger.ex, ledger/    проведение, правка и удаление, изменение баланса, история
  categories.ex, tags.ex, budgets.ex, reports.ex, activity.ex
  jobs.ex, jobs/        очередь фоновых задач в PostgreSQL: виды задач, постановка, повторы; runner.ex — исполнитель
  web/
    router.ex           публичные маршруты и маршруты пользователя
    workspace_router.ex всё внутри /api/workspaces/:wid
    auth.ex             токен или cookie → пользователь и сессия, членство → scope
    response.ex         ответы и ошибки ядра → статусы HTTP
    serializer.ex       форма данных в ответах
    error_messages.ex   код ошибки валидации → английский текст
```

Доменная функция принимает `%Scope{}` и map со строковыми ключами и возвращает `{:ok, v}`, `:ok` или `{:error, reason}`:

| Результат | HTTP |
|---|---|
| `{:ok, v}` / `:ok` | 200, 201 / 204 |
| `{:error, {:invalid, %{"field" => %{code: …}}}}` | 422 |
| `{:error, :not_found}` (и чужой workspace) | 404 |
| `{:error, :forbidden}` | 403 |
| `{:error, :idempotency_key_reused \| :id_taken \| :last_owner \| :stale}` | 409 |
| `{:error, {:rate_limited, s}}` | 429, `retry-after` |
| нет токена | 401 |

## Формат API

Все маршруты — в [`openapi.json`](../docs/openapi.json). Кроме входа (`/api/auth/email/code`, `/api/auth/email/verify`, `/api/auth/password`) и валют нужен `Authorization: Bearer <token>` или cookie браузера (`"session": "cookie"` при входе). Успех — объект под именем ресурса (`{"account": …}`, `{"accounts": […]}`, `{"transactions": […], "next_cursor": …}`, `{"report": …}`); ошибка — `{"error": "<код>"}`, у валидации ещё `"errors"` по полям:

```json
{"error": "invalid", "errors": {
  "amount": {"code": "too_many_decimals", "currency": "JPY", "decimals": 0, "message": "JPY allows at most 0 decimal places"}
}}
```

Id — UUID-строки, деньги — десятичные строки рядом с валютой, даты — `YYYY-MM-DD`, время — ISO 8601 UTC.
