# App settings

Small JSON values that everyone in the app shares, such as feature flags and limits. People edit them under Settings, Configuration. Code reads them as typed values.

There is nothing to configure. They live in the key-value table, under `APP_SETTING:<key>`.

## Use one in code

```blood
@derive(std.Json)
@std.Json(rename_all: "camelCase")
struct Limits { max_upload_mb: u64 = 10 }

let limits = groot.settings.value<Limits>("limits")? ?? Limits {}
groot.settings.put("limits", groot.settings.Input.of(limits, "Upload limits"))?
```

`value` is `.None` when nobody has set the key. A stored value that doesn't fit the type is an error, because people can type anything in the editor. The caller needs `sql.Db`, `std.sys.Clock` and `std.Log`.

## Who can see them

Every signed-in user can read and change every setting. There is no admin check, and values are shown as they are. **Don't keep secrets here:** put API keys and passwords in the environment. The log names the key that changed, never its value.

## Routes

All are under `/api/v1/settings` and need a signed-in user.

| Route | What |
| ----- | ---- |
| `GET /` | every setting |
| `POST /` | create one: `{key, value, description}`. 409 when the key exists |
| `GET /{key}` | one setting, or 404 |
| `PUT /{key}` | create or replace: `{value, description}` |
| `DELETE /{key}` | remove it |

Write a slash in a key as `%2F`: `/api/v1/settings/limits%2Fupload`. `POST` refuses a key that no address could reach afterwards, such as `a//b` or `..`.
