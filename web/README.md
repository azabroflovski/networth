# networth — веб-клиент

Vue 3 + vue-router, Vite, TypeScript; примитивы интерфейса — Reka UI со своими стилями; линтер и форматтер — oxlint и oxfmt. Пакетный менеджер и запуск скриптов — bun. Решения — [DECISIONS «Веб-клиент»](../docs/DECISIONS.md).

Все команды выполняются в папке `web/`.

```sh
bun install
bun run dev          # http://localhost:5173, /api проксируется на http://localhost:4000
```

| Скрипт                      | Что делает                                                |
| --------------------------- | --------------------------------------------------------- |
| `bun run build`             | проверка типов (`vue-tsc`) и сборка в `dist/`             |
| `bun run lint`              | oxlint                                                    |
| `bun run fmt` / `fmt:check` | oxfmt: отформатировать / проверить                        |
| `bun run api:types`         | типы API `src/lib/api/schema.d.ts` из `docs/openapi.json` |

Раскладка `src/`:

- `main.ts`, `App.vue`, `router.ts` — вход; `app/` — оболочка (сайдбар, «С чего начать»), сессия, тема, список страниц.
- `lib/` — без компонентов: `api/` (клиент и типы из `docs/openapi.json`; `schema.d.ts` генерируется и коммитится), `money/` (суммы в `bigint`, без float), `dates.ts`, `search.ts`, `i18n/` (`ru.ts` задаёт ключи, `en.ts` обязан их повторить; текст в шаблонах — только через `t()`).
- `ui/` — кит на Reka (`/ui` в разработке показывает его), `confirm.ts`, `notice.ts`; `ui/styles/tokens.css` — цвета, шрифт, размеры, цвет в компоненте — только через эти переменные. Глобальные классы — с префиксом `ui-`.
- `workspace/` — данные пространства: `store.ts` (что загружено), `load.ts` (загрузка и `refresh()` после записи), по модулю на ресурс API (`transactions.ts`, `accounts.ts`, `recurring.ts`, `reports.ts`, …). Запросы к API — только здесь; компоненты зовут эти функции.
- Фичи — папкой: `transactions/`, `composer/` (поле на главной), `accounts/`, `people/`, `recurring/`, `report/`, `category/`, `rates/`, `command/` (⌘K), `period/`, `settings/`, `welcome/`, `activity/`. Внутри — компоненты и чистая логика с тестами рядом.
- `pages/` — страницы маршрутов: собирают фичи.

Кит снаружи не правят. Вид меняется пропсами и вариантами (`UiAmountField large`, `UiDatePicker chip`, `UiInlineCombobox bare`/`quiet`, `UiTableRow still`), кнопка своего вида — слотом `#trigger` (`UiMenu`, `UiDayMenu`); `class` и `style` у пикеров ложатся на их корень, чтобы страница могла их расставить. Таблицы — `UiTableHead` и `UiTableRow`, колонки — `--cols` на таблице, меню строки — в ячейке `ui-row-actions`. `:deep` — только внутри кита или своей фичи (поле на главной и его чипы).

Компонент — разметка и связка. Логика, которую можно проверить без браузера, — в `.ts` рядом, с тестом (`transactions/list.ts`); состояние с поведением — в `use*.ts` (`useCellEditing`, `useEntryQueue`). Компонент больше ~300 строк делится по смыслу, а не по размеру: строка таблицы, заголовок дня, разбивка чека. Формы — из `UiForm`, `UiFieldGroup`, `UiFieldRow`, `UiField`, без своих подписей и отступов.

`vue-tsc` проверяет и шаблоны: компонент без импорта и неиспользуемое имя — ошибка сборки (`checkUnknownComponents`, `noUnusedLocals`).

Тесты (`*.test.ts`) исключены из `tsconfig.json`, чтобы типы bun не смешивались с браузерными.
