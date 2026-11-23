# networth — веб-клиент

Vue 3 + vue-router, Vite, TypeScript; примитивы интерфейса — Reka UI со своими стилями; линтер и форматтер — oxlint и oxfmt. Пакетный менеджер и запуск скриптов — bun. Решения — [DECISIONS «Веб-клиент»](../docs/DECISIONS.md).

Все команды выполняются в папке `web/`.

```sh
bun install
bun run dev          # http://localhost:5173, /api проксируется на http://localhost:4000
```

| Скрипт                      | Что делает                                            |
| --------------------------- | ----------------------------------------------------- |
| `bun run build`             | проверка типов (`vue-tsc`) и сборка в `dist/`         |
| `bun run lint`              | oxlint                                                |
| `bun run fmt` / `fmt:check` | oxfmt: отформатировать / проверить                    |
| `bun run api:types`         | типы API `src/api/schema.d.ts` из `docs/openapi.json` |

Раскладка `src/`:

- `App.vue`, `AppSidebar.vue` — оболочка; `pages/` — страницы маршрутов, `settings/` — разделы настроек.
- `api/` — `client.ts` (запросы, ошибки) и типы из `docs/openapi.json` (`schema.d.ts` генерируется и коммитится, CI проверяет свежесть).
- `session.ts` — вход, регистрация, текущий workspace; `data.ts` — данные workspace и действия над ними; `workspaces.ts` — участники, приглашения, удаление.
- `transactions/` — таблица операций: `rows.ts` превращает операцию API в строку, `draft.ts` — строку в запрос, `TransactionTable.vue` — ввод и правка по ячейкам.
- `ui/` — базовые компоненты на Reka (`/ui` в разработке показывает их); глобальные классы — с префиксом `ui-`.
- `styles/tokens.css` — цвета, шрифт, размеры; цвет в компоненте — только через эти переменные.
- `money.ts` — суммы в `bigint`, без float; `dates.ts`, `month.ts` — даты и месяц из адреса.
- `i18n.ts`, `locales/` — `ru.ts` задаёт ключи, `en.ts` обязан их повторить; текст в шаблонах — только через `t()`.

Тесты (`*.test.ts`) исключены из `tsconfig.json`, чтобы типы bun не смешивались с браузерными.
