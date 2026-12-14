# networth

Учёт личных финансов с несколькими пользователями и финансовыми пространствами (workspaces). В основе — ledger с двойной записью: каждая операция создаёт сбалансированные проводки, балансы считаются из проводок. Ошибку исправляют правкой или удалением операции, а журнал активности хранит, что было и кто менял (DECISIONS «Правка операций»).

**Границы.** Приложение учитывает деньги, а не двигает их: нет подключения к банкам и автоматической конвертации валют: курсы ЦБ загружаются только для оценки общего итога и в учёт не попадают. Отрицательный баланс допустим. AI-ввод, когда появится, будет отдельным клиентом ядра (DECISIONS «HTTP API»).

## Репозиторий

```
server/              JSON API на Elixir — запуск, API, код: server/README.md
web/                 веб-клиент на Vue — запуск и скрипты: web/README.md
docs/                общая документация продукта
deploy/              развёртывание: networth.money и dev.networth.money — deploy/README.md
docker-compose.yml   PostgreSQL 19 для разработки
AGENTS.md            правила работы в репозитории (CLAUDE.md импортирует его)
bin/dev              запуск API и веб-клиента одной командой
```

## Документация

- [server/README.md](server/README.md) — запуск сервера, окружение, HTTP API, раскладка кода
- [docs/DOMAIN.md](docs/DOMAIN.md) — доменная и финансовая модель, инварианты, примеры проводок
- [docs/DECISIONS.md](docs/DECISIONS.md) — действующие решения: что выбрано и почему
- [docs/ROADMAP.md](docs/ROADMAP.md) — что сделано, что дальше, ограничения
- [docs/openapi.json](docs/openapi.json) — контракт HTTP API (OpenAPI 3.1): из него клиент генерирует типы
- Схема БД — в `server/priv/migrations/*.sql`

## Быстрый старт

```sh
bin/dev                          # API на :4000 и веб-клиент на http://localhost:5173, Ctrl+C — остановить оба
```

Локальные настройки и секреты (ключи провайдеров входа) — в `.env` в корне: `cp .env.example .env`; `bin/dev` читает его, в git он не попадает.

Скрипт поднимает PostgreSQL из `docker-compose.yml`, если на порту 5432 (или `POSTGRES_PORT`) ничего не слушает, ставит зависимости, создаёт базу и применяет миграции. Демо-данные — отдельно, один раз: `cd server && mix db.seed` (вход `demo@networth.local` / `demo-password` через «Войти с паролем»; новый аккаунт — кодом, который сервер пишет в лог, пока не подключена отправка писем).

По частям:

```sh
docker compose up -d --wait      # PostgreSQL
cd server
mix deps.get
mix db.setup && mix db.seed      # база и демо-данные
mix run --no-halt                # API на http://localhost:4000
cd web && bun install && bun run dev
```
