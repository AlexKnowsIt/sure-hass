# Sure (Finances)

Home Assistant add-on that runs [Sure](https://github.com/we-promise/sure) from the official `ghcr.io/we-promise/sure` image. Repository: <https://github.com/AlexKnowsIt/sure-hass>. Install steps are in the [repository README](../README.md).

## What is bundled

- Sure: Puma web server (port 3000, exposed as 1234) and the Sidekiq worker.
- PostgreSQL 16, data in `/data/postgres`, listening on `127.0.0.1` inside the container only.
- Redis, append-only file in `/data/redis`, listening on `127.0.0.1` only.

Everything long-running runs as an unprivileged user. Uploads are stored in `/data/storage`.

## Options

| Option | Default | Notes |
| --- | --- | --- |
| `onboarding_state` | `open` | `open`, `invite_only` or `closed`. Seeds the value on first boot only; once saved in **Settings > Self-Hosting** in Sure, the stored value wins. Both `invite_only` and `closed` block creating the first account (`closed` disables the registration page, `invite_only` requires an invite code), so keep `open` until your account exists, then switch. |
| `ssl` | `false` | Serve HTTPS directly from Sure, with a certificate from Home Assistant's `/ssl` folder. Needed for bank sync via Enable Banking, which only redirects back to `https://` URLs. See [HTTPS](#https). |
| `certfile` | `fullchain.pem` | Certificate chain, relative to `/ssl`. |
| `keyfile` | `privkey.pem` | Private key, relative to `/ssl`. |
| `env_vars` | `[]` | List of `name`/`value` pairs passed to Sure as environment variables (SMTP, AI providers, Rails tuning). |

```yaml
env_vars:
  - name: SMTP_ADDRESS
    value: smtp.example.com
```

Entries are applied after the add-on's own defaults, so they can override them. Names must match `[A-Za-z_][A-Za-z0-9_]*`, otherwise the add-on refuses to start. Only names are logged, never values.

## HTTPS

With `ssl` on, Puma serves TLS on port 1234 and plain HTTP is no longer accepted. Sure stays on your LAN; nothing has to be exposed to the internet.

1. Pick a hostname under a domain you own, e.g. `sure.example.com`, and point it at the Home Assistant host's LAN IP (public DNS or your router's local DNS). Routers with DNS rebind protection, such as a FRITZ!Box, need an exception for that hostname.
2. Get a certificate for it with the Let's Encrypt add-on using a DNS-01 challenge, so no port has to be open. It writes `fullchain.pem` and `privkey.pem` to `/ssl`.
3. Turn on `ssl` and restart the add-on. Open Sure at `https://sure.example.com:1234`.
4. For Enable Banking, allow the redirect URL `https://sure.example.com:1234/enable_banking_items/callback`. Sure builds the callback from the address in your browser, so always open it under that hostname.

The certificate is read at start. After a renewal, restart the add-on. If `ssl` is on and a file is missing, the add-on refuses to start instead of falling back to HTTP.

## Backups

- The add-on uses `backup: cold`: Home Assistant stops it during a backup, so the PostgreSQL files are consistent. Database, Redis, uploads and the secret key are all in the normal Home Assistant backup.
- On every start, before migrations run, the add-on writes a `pg_dump` to `/data/backups` and keeps the 3 newest. If that dump fails, startup aborts.
- Enable **Back up before update** in Home Assistant and add-on **Auto update**.

Restore a dump into the running add-on (find the container name with `docker ps --filter name=sure`):

```
docker exec <name> sh -c 'ls /data/backups'
docker exec <name> sh -c 'pg_restore -h /run/postgresql -U sure -d postgres --clean --if-exists --create /data/backups/<file>.dump'
```

The app holds open connections that block `--clean`; disconnect them first with `psql -h /run/postgresql -U sure -d postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='sure' AND pid <> pg_backend_pid()"` (run it through `docker exec` as well), and restart the add-on afterwards. To restore a dump from outside, copy it into `/data/backups` first (for example with the Samba or SSH add-on, under the add-on's data folder).

## Security notes

- By default Sure is served over plain HTTP on the LAN at port 1234. Turn on `ssl` for HTTPS (see [HTTPS](#https)). If you put your own TLS reverse proxy in front instead, leave `ssl` off and add `RAILS_ASSUME_SSL=true` to `env_vars`.
- `SECRET_KEY_BASE` is generated once and stored in `/data/secret_key_base` (mode 600). It also protects credentials stored in the database, so Home Assistant backups contain everything needed to read your data: encrypt your backups.
- The Active Record encryption keys (`ACTIVE_RECORD_ENCRYPTION_*`) are set explicitly on every start, derived from `SECRET_KEY_BASE` exactly as Sure derives them itself. Existing encrypted data stays readable. Never change `SECRET_KEY_BASE` afterwards. To use your own keys, set all three in `env_vars`.
- PostgreSQL uses trust authentication on loopback only, which is acceptable because only this add-on's own processes share the container.

## Migrating from an external PostgreSQL

On the old database:

```
pg_dump -Fc -h <host> -U <user> <database> > sure.dump
```

Copy `sure.dump` to `/data/backups` of the new add-on, start it once, then restore as above. The secret key is generated by the add-on. If your old database stores encrypted credentials, add your old `SECRET_KEY_BASE` to `env_vars` so they stay readable.

## Architectures

`amd64` and `aarch64`.
