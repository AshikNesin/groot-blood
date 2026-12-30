# groot-blood

A starting point for web apps in [Blood](https://blood-lang.org/), with groot's React UI. It has the features of [groot](https://github.com/ashiknesin/groot) (TypeScript) and [groot-go](https://github.com/ashiknesin/groot-go) (Go) and the same API, so the UI is the same.

| | |
| --- | --- |
| Accounts | First-run setup, password sign-in, sessions, [passkeys](docs/passkeys.md), rate limits |
| Files | Upload, folders, ZIP, on [local disk or S3](docs/storage.md) |
| Jobs | [Queue, retries, schedules](docs/jobs.md) and a dashboard |
| MCP | [Server for AI assistants](docs/mcp.md), with OAuth and API keys |
| AI | [Text, typed answers, embeddings](docs/ai.md) from eight providers |
| Settings | [Values you edit in the UI](docs/settings.md) and read in code |
| Running it | [Logs and OTLP export](docs/logging.md), [push messages](docs/notifications.md), [Docker](docs/deploy.md) |

The database is SQLite. A built app is one 10 MB program plus the UI's files.

## Start

You need [Blood](https://blood-lang.org/) 0.0.27, Node 22 with pnpm, clang and lld.

```sh
make dev     # open http://localhost:5173 and create the first account
make test
make build   # bin/app and web/dist
```

`app/src/todos` is the example feature: its table, routes, jobs and MCP tools. [AGENTS.md](AGENTS.md) says where things go and how to add your own.

## A new project

```sh
./new-app shop
```

This makes `../shop` with its own app, UI, Dockerfile and CI. groot itself stays a versioned dependency, so `make upgrade TAG=v0.2.0` brings a project up to date. [More](docs/new-app.md).

## Good to know

- **Blood is young.** `workspace.blood` pins 0.0.27. Its cryptography and TLS are Blood's own and haven't been audited. A weekly workflow tries the newest release and only reports.
- **A bug such as an index out of range ends the whole process,** not one request. Run the app under something that restarts it, as Docker's `--restart` does. Writes that were answered are safe.
- **It must run behind a proxy that sets `X-Forwarded-For`** for rate limits to tell visitors apart: Blood doesn't give handlers the caller's address.
