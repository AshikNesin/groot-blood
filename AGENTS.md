# groot-blood

A boilerplate for apps in [Blood](https://blood-lang.org/) with groot's React UI. It speaks the same `/api/v1` as [groot](https://github.com/ashiknesin/groot) and [groot-go](https://github.com/ashiknesin/groot-go), so the UI in `web/vendor/groot` runs on it unchanged.

```sh
make dev     # app on :3000 and UI on :5173
make check   # type-check, about a second: run it after every edit
make test    # every test
make build   # bin/app and web/dist
```

Blood is new. Before you write any, read `~/.blood/toolchains/*/share/skill/SKILL.md`, and look things up instead of guessing: `blood guide language`, `blood map --sig 'pkg.*'` (signatures), `blood show --docs NAME`, `blood pkg search WORD`.

## Where things go

| Folder | What | Depends on |
| ------ | ---- | ---------- |
| `groot/` | the kit: everything apps share | Blood's packages. Never `app` |
| `app/` | the application: the part a new project replaces | `groot` |
| `web/` | the UI. `web/vendor/groot` is a copy: change it in groot | |

In `groot/`, one folder is one feature and one namespace (`groot/auth` is `groot.auth`). `groot/core` holds what every feature uses. `groot/kit.blood` mounts the kit's routes, and `app/src/routes.blood` mounts the kit and the app's features.

## How a request flows

`groot/core/server.blood`. The reactor thread answers `/health` and hands everything else to a worker, so a handler may block: hash a password, call an AI provider, wait for a write. A worker matches the request against the app's routes, runs the handler, and wraps the answer in the envelope.

A **trap** (index out of range, integer overflow, `requires` broken) ends the whole process. Check lengths before you index, and use `catch`, `??` or `std.u64.saturating_sub` on anything that comes from outside.

## Writing a feature

Copy `app/src/todos`: `todos.blood` has the functions and SQL, `routes.blood` the routes.

- **Routes** are a `service` with `@derive(http.Api)` and a `Live` layer. Every operation `fails { http.Answered }`.
- **Refusals** are `fail groot.api.not_found("Todo not found")` and its siblings in `groot/core/api.blood`. Validate with `groot.api.Fields` or `groot.api.invalid`. A custom code is `groot.api.refuse(status, "CODE", "message")`. Never return a success-shaped error.
- **A name with a slash in a path** (`a%2Fb`) is a 400 unless the route has `encoding: .Encoded` and the path is in `slashed_paths` in `groot/core/config.blood`. A name that may end in a slash goes in the query.
- **SQL errors** become `catch { e => fail groot.api.db(e) }`: a duplicate is a 409, the rest a logged 500.
- **JSON** is camelCase: `@derive(std.Json) @std.Json(rename_all: "camelCase")`. Give request fields defaults, so a missing one is your message and not the decoder's.
- **Times** are Unix milliseconds in the database and `groot.time.Time` in Blood, which JSON shows as `2026-01-02T03:04:05.000Z`. Now is `groot.time.now_ms()`.
- **An answer with headers** is `http.With<T>`. One that isn't enveloped JSON is an `http.Response` through `groot.api.raw(..)`.
- **The signed-in user:** mount the feature behind `groot.auth.require(r.req)` and provide `groot.auth.Caller.Is(user)`, as `todos` does. Handlers read `groot.auth.Caller.user()`.
- **Settings and environment:** `needs { groot.Conf }`, then `groot.Conf.config()` or `groot.Conf.env().var("NAME")`.
- **Rate limits:** `groot.ratelimit.guard(..)` in the mount, as `Kit.Live.auth` does.
- **Tables:** the app's go in `app/src/migrations.blood`, the kit's in `groot/core/schema.blood`. Never edit one that has shipped.
- **Jobs, MCP tools, files, AI, push messages:** `app/src/todos/jobs.blood` and `mcp.blood` are examples, and `docs/` has a page for each.
- **Outbound HTTPS:** `needs { http.Client }`. That client may reach private addresses. To fetch an address a stranger gave you, wrap the call in `provide { http.Client.Live }`.

## Tests

Put them in `NAME_tests.blood` beside the code. A test in an ordinary file runs in every project that fetches groot, which refuses one that provides a real clock, disk or random source.

Whole-app tests use `groot.testing` (`app/src/app_tests.blood` shows how): provide `groot.testing.Kit`, sign in with `groot.testing.sign_in()?`, then `groot.testing.call(.Post, "/api/v1/todos", me, body)`. That goes through everything a real request does but the socket and the reactor's own routes, so check a path with `%2F` or a large body over a real socket. Use `sql.sqlite.Memory`, `http.Client.Stub(.empty())` for the network, `std.sys.Clock.Test` for time and `std.sys.MemFs` for files.

`blood check` and `blood test` don't build the program. `make run` or `make build` can still refuse code they accept, so run one before you finish.

## Blood that surprises

- A fixed list `[a, b]` is an array: write `let xs: Vec<T> = [..]` to push or call `.contains`.
- No `!` to unwrap an `Option`: `x ?? fallback`, `let .Some(v) = x else { return .. }`, or `x.get()?` in a test.
- A closure in a condition needs parentheses: `if (xs.any { x => x.ok }) { .. }`.
- `catch` arms name the error type: `sql.Error.UniqueViolation => ..`, then `e => ..`. With several error types, `e` can only be raised again.
- `$` starts interpolation: write `$$` for a dollar. `"$user.name"` is `$user` then `.name`; write `"${user.name}"`.
- A `str` has no `.bytes()`: `std.bytes.of_str(s)`. `s[a..b]` is a view: add `.clone()` to keep it.
- A layer can't return a view of its state: return a clone.
- `linear` values (tasks, channels, sinks, signal watchers) must be used up on every path. `defer x.release()` right after you make one.
- Two routes can't share an id, and a path's parameter has the same name in every method.
- `exec()` returns an `i64`.
- `priv fn T.f` can be called only in its file, a plain `priv fn` in its whole namespace, and a `priv` layer only provided in its file.
- One `provide` can't have two layers for a service, unless the second needs the first. Nest a `provide` to replace one.
- `fork` can't take ownership of a value from outside: send it through a `Channel`. In one `scope`, put a loop of forks after the single ones.
- Open `std.sys.Signals` before the first `fork`, or SIGTERM kills the app.
- `s[a..b]` that cuts a character in half is a trap: use `s.floor_char_boundary(n)`.
- `@http.body` refuses an empty body. For an optional one, take `@http.request(req)` and look at `req.body_bytes()`.
- `http.Response.content_type` is a field, not one of its `headers`.
