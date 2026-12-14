# Развёртывание

Сервер общий, Hetzner: как он устроен — репозиторий `hetzner-infra` (README, разделы «Deploy» и «PostgreSQL»). Здесь — что относится к networth.

| | prod | dev |
|---|---|---|
| адрес | https://networth.money | https://dev.networth.money |
| ветка | `master` | `dev` |
| проект на сервере | `/srv/networth` | `/srv/networth-dev` |
| API | 127.0.0.1:3069 | 127.0.0.1:3070 |
| база (общий PostgreSQL) | `networth` | `networth_dev` |
| секреты | `/etc/networth.env` | `/etc/networth-dev.env` |
| секрет ключа деплоя в GitHub | `DEPLOY_KEY_PROD` | `DEPLOY_KEY_DEV` |

**Деплой.** Пуш в `master` или `dev` → CI → `.github/workflows/deploy.yml`: на GitHub собираются релиз сервера (со своим Erlang, Ubuntu 24.04 как на сервере) и веб-клиент, сборка `server/` + `web/` уходит в `releases/<hash>`, `deploy-activate` переключает `current` и перезапускает юнит. Юнит перед стартом применяет миграции; не поднялся — откат на прошлую сборку. nginx отдаёт `web/` из `current`, `/api` — в приложение.

**Секреты** (`/etc/<project>.env`, 600): `DATABASE_URL`, `PUBLIC_URL`; по мере появления — `RESEND_API_KEY`, `MAIL_FROM`, `GOOGLE_*`, `GITHUB_*` (callback — `<PUBLIC_URL>/api/auth/<provider>/callback`). После правки — `systemctl restart <project>`.

**Схема поменялась** (миграция правлена на месте) — база пересоздаётся, данные пропадают; миграции применятся при старте:

```sh
ssh hetzner
systemctl stop networth-dev
docker exec postgres-db-1 psql -U postgres -c 'DROP DATABASE networth_dev WITH (FORCE)' -c 'CREATE DATABASE networth_dev OWNER networth_dev' -c 'REVOKE CONNECT ON DATABASE networth_dev FROM PUBLIC'
systemctl start networth-dev
```

**Демо-данные на dev** (`demo@networth.local` / `demo-password`, то же, что `mix db.seed`; повтор ничего не меняет):

```sh
ssh hetzner 'set -a; . /etc/networth-dev.env; LANG=C.UTF-8 RELEASE_DISTRIBUTION=none RELEASE_TMP=/tmp /srv/networth-dev/current/server/bin/networth eval "Networth.Release.seed()"'
```

**Установка руками, под root** (один раз и после правки файлов здесь):

```sh
scp deploy/networth.service deploy/networth-dev.service hetzner:/etc/systemd/system/
scp deploy/networth.money.conf deploy/dev.networth.money.conf hetzner:/etc/nginx/conf.d/
ssh hetzner 'systemctl daemon-reload && systemctl enable networth networth-dev && nginx -t && systemctl reload nginx'
```

Сертификат один на оба адреса — `certbot certonly --nginx -d networth.money -d dev.networth.money --cert-name networth.money`, до установки конфигов nginx. Логи — `journalctl -u networth`, откат — `ssh hetzner deploy-activate networth <сборка>`.
