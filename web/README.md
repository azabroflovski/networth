# networth — веб-клиент

Vue 3 + vue-router, Vite, TypeScript; примитивы интерфейса — Reka UI со своими стилями; линтер и форматтер — oxlint и oxfmt. Пакетный менеджер и запуск скриптов — bun. Решения — [DECISIONS 41–46](../docs/DECISIONS.md).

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

- `App.vue`, `AppSidebar.vue` — оболочка: сайдбар и область страницы (DECISIONS 46); `pages/` — страницы маршрутов.
- `operations/` — история и ввод операций: `rows.ts` превращает операцию API (проводки) в строку истории, `OperationList.vue` — список с правкой в строке, `OperationEntry.vue` — строка ввода.
- `sample.ts` — временно вместо API: примерные данные в форме ответов API и те же действия (провести, исправить, удалить, сменить описание). Уйдёт, когда появится вход.
- `styles/tokens.css` — цвета, шрифт (Onest), отступы, размеры; `styles/base.css` — сброс и общие правила. Цвет в компоненте — только через переменные из `tokens.css`.
- `ui/` — базовые компоненты (`UiButton`, `UiTextField`, `UiAmountField`, `UiMoney`, `UiCombobox`, `UiDialog`, `UiPageHeader`); в разработке собраны на странице `/ui`. Глобальные (не scoped) классы компонентов — с префиксом `ui-`, чтобы не задеть классы страниц.
- `money.ts` — суммы: `bigint` минимальных единиц, наружу — десятичная строка, как в API; float не используется. `dates.ts` — даты и месяцы, `month.ts` — месяц из адреса.
- `api/` — типы из `docs/openapi.json`. `i18n.ts`, `locales/` — переводы.

Тесты исключены из `tsconfig.json`, чтобы типы bun не смешивались с браузерными; `vue-tsc` их не проверяет.

`src/api/schema.d.ts` генерируется и коммитится; после правки `docs/openapi.json` — `bun run api:types`, CI проверяет, что файл не устарел.

Переводы: `src/locales/ru.ts` — эталон ключей, `en.ts` обязан содержать те же ключи (проверяет TypeScript). Текст в шаблонах — только через `t("key")`; исключение — служебная страница `/ui`.

TypeScript — 6.x: на TypeScript 7 (нативный компилятор) не работают `vue-tsc` и `openapi-typescript`.
