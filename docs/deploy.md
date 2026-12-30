# Deploying

## With Docker

```sh
make docker        # builds the image, named after the project
docker run -d --name app -p 3000:3000 -v app-data:/data \
  -e ADMIN_AUTH_KEY="$(openssl rand -base64 48)" \
  -e ORIGIN=https://app.example.com \
  groot-blood
```

Keep the `ADMIN_AUTH_KEY` you make: adding more accounts through `/api/v1/auth/users` asks for it. Open the app right after the first start and create your account, because until then anyone who reaches it can.

The image holds `bin/app` and `web/dist`, runs as the user `app` (id 10001), and keeps everything it writes in `/data`: the database and the uploads. Mount a volume there or you lose them with the container. If you mount a folder of the host instead, make it writable first: `chown 10001 folder`.

| Variable | In the image | |
| -------- | ------------ | - |
| `ADMIN_AUTH_KEY` | | required |
| `ORIGIN` | | the address people open, with `https://`. Sign-in needs it to be right |
| `PORT` | `3000` | |
| `DATABASE_URL` | `/data/prod.db` | |
| `UPLOADS_DIR` | `/data/uploads` | |
| `TRUSTED_PROXIES` | | the addresses of the proxy in front, so that the app sees who is calling: `10.0.0.0/8` |

The app speaks plain HTTP. Put a proxy that handles HTTPS in front (Caddy, nginx, your platform's).

`docker stop` sends SIGTERM: the app finishes the requests it has, sends its last logs and exits. `/health` answers while it runs, and the image checks that itself. `/ready` also checks the database.

Run one container at a time on a volume: SQLite is a file, and two apps shouldn't share it.

### Back up

Copying `prod.db` alone while the app runs can miss the newest changes. Stop the app and copy all of `/data`, or use SQLite's own backup from the host:

```sh
sqlite3 /path/to/data/prod.db ".backup backup.db"
```

### The compiler in the image

The `Dockerfile` downloads the Blood release it names and checks it against a SHA-256 written there. For another version, change `BLOOD_VERSION` and both checksums (from the release's `SHA256SUMS.txt`) together with `toolchain` in `workspace.blood`.

The program is built for any x86-64 or arm64 machine that Blood supports (`BLOOD_CPU=generic`), not for the machine that built it.

## Without Docker

`make build` makes `bin/app` and `web/dist`. Copy both, keep that layout, and start `bin/app` from the folder that holds them, with `APP_ENV=production` and the variables above. A `.env` file beside them works too.

## GitHub Actions

- `ci.yml` runs `make check`, `make test` and `make build` on every pull request and on `main`.
- `blood-latest.yml` tries the newest Blood release every Monday. It changes nothing: a failed run tells you that upgrading needs work.
- `new-app.yml` makes a project with `./new-app` and tests it. Only this repository has it.
