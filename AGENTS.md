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
- **SQL errors** become `catch { e => fail groot.api.db(e) }`: a duplicate is a 409, the rest a logged 500.
- **JSON** is camelCase: `@derive(std.Json) @std.Json(rename_all: "camelCase")`. Give request fields defaults, so a missing one is your message and not the decoder's.
- **Times** are Unix milliseconds in the database and `groot.time.Time` in Blood, which JSON shows as `2026-01-02T03:04:05.000Z`. Now is `groot.time.now_ms()`.
- **An answer with headers** is `http.With<T>`. One that isn't enveloped JSON is an `http.Response` through `groot.api.raw(..)`.
- **The signed-in user:** mount the feature behind `groot.auth.require(r.req)` and provide `groot.auth.Caller.Is(user)`, as `todos` does. Handlers read `groot.auth.Caller.user()`.
- **Settings and environment:** `needs { groot.Conf }`, then `groot.Conf.config()` or `groot.Conf.env().var("NAME")`.
- **Rate limits:** `groot.ratelimit.guard(..)` in the mount, as `Kit.Live.auth` does.
- **Tables:** the app's go in `app/src/migrations.blood`, the kit's in `groot/core/schema.blood`. Never edit one that has shipped.
- **Outbound HTTPS:** `needs { http.Client }`. That client may reach private addresses. To fetch an address a stranger gave you, wrap the call in `provide { http.Client.Live }`.
- **Background work:** a `groot.Background` layer, or a job.

## Tests

Put them in `NAME_tests.blood` beside the code. Whole-app tests use `groot.testing` (`app/src/app_tests.blood` shows how): `groot.testing.sign_in()?`, then `groot.testing.call(.Post, "/api/v1/todos", me, body)`, which goes through everything a real request does but the socket. Use `sql.sqlite.Memory`, `http.Client.Stub(.empty())` for the network, `std.sys.Clock.Test` for time and `std.sys.MemFs` for files.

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
