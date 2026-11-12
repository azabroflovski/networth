# networth — веб-клиент

Vue 3 + vue-router, Vite, TypeScript; линтер и форматтер — oxlint и oxfmt. Пакетный менеджер и запуск скриптов — bun. Решения — [DECISIONS 41–42](../docs/DECISIONS.md).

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

`src/api/schema.d.ts` генерируется и коммитится; после правки `docs/openapi.json` — `bun run api:types`, CI проверяет, что файл не устарел.

Переводы: `src/locales/ru.ts` — эталон ключей, `en.ts` обязан содержать те же ключи (проверяет TypeScript). Текст в шаблонах — только через `t("key")`.

TypeScript — 6.x: на TypeScript 7 (нативный компилятор) не работают `vue-tsc` и `openapi-typescript`.
