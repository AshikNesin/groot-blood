# MCP

The app is a [Model Context Protocol](https://modelcontextprotocol.io) server at `/mcp`: AI clients such as Claude or Cursor call its tools as a signed-in user. The code is in `groot/mcp`.

## Signing in

- **An API key.** The user makes one in Settings → MCP and gives it to the client, which sends `Authorization: Bearer groot_sk_..`. The key is shown once.
- **OAuth.** The user gives the client the address of `/mcp` and nothing else. The client finds the sign-in server, registers itself (or names an HTTPS document about itself), and opens `/connect`, where the user allows or declines it. Connected apps are listed in Settings → MCP. Disconnecting one ends its tokens at once.

Keys and tokens are stored as hashes. An access token lasts an hour, and each refresh replaces both tokens. A key opens `/mcp` and nothing else.

## Offering tools

A feature brings its tools as a layer. `app/src/todos/mcp.blood` is the example:

```blood
pub layer Tools: groot.mcp.Tools needs { groot.mcp.Tools, sql.Db, std.sys.Clock, std.Log } {
    fn list(caller: groot.mcp.Caller) -> Vec<groot.mcp.Tool> {
        let tools = groot.mcp.Tools.list(caller)
        tools.push(groot.mcp.Tool.new("add_note", "Add note", "Save a note.").takes<NewNote>().gives<Note>())
        tools
    }
    fn call(mut c: groot.mcp.Call) -> groot.mcp.Reply fails { http.Answered } {
        match c.name {
            "add_note" => groot.mcp.Reply.of(create(c.args<NewNote>()?)?),
            _ => groot.mcp.Tools.call(mut c)?,
        }
    }
}
```

Then add the layer in `main.blood`, after the ones before it: `groot.mcp.Tools.None, app.todos.Tools, app.notes.Tools`.

- `takes<T>()` and `gives<T>()` need `@derive(std.Json, std.JsonSchema)`. A field's `///` comment is its description.
- `.rule("title", "minLength", "1")` tightens an argument. `takes_schema(json)` takes a whole JSON Schema instead.
- The arguments are checked before `call` runs. The model reads what was wrong and can try again.
- Refuse with `groot.api.not_found("Note not found")` and the like: the model reads the message. Errors of 500 and above only say "Internal server error".
- `c.caller` is who calls. Leave a tool out of `list` and that caller can't use it.
- `groot.mcp.tools_changed()` tells listening clients to ask for the list again.
- The kit adds `whoami`.

A notification sent with `c.notify(..)` reaches the client together with the answer, not while the tool runs.

## Settings

Under `mcp` in the config:

| Setting | Default | |
| ------- | ------- | - |
| `path` | `/mcp` | Where the endpoint is |
| `allowed_origins` | none | Other sites whose pages may call it. The app's own and `CORS_ALLOWED_ORIGINS` always may |
| `dynamic_client_registration` | on | Clients may register themselves |
| `client_id_metadata_documents` | on | Clients may name an HTTPS document about themselves |
| `legacy_clients` | on | Serve the 2025 protocol versions too |
| `access_token_ttl_ms`, `refresh_token_ttl_ms` | an hour, 30 days | |
| `server_name`, `server_version`, `instructions` | `groot`, `1.0.0`, none | What clients are told |

`rate_limits.oauth` limits `/oauth/*` by address. `ORIGIN` must be the address clients use: tokens are bound to it.

A client's document is fetched only over HTTPS and from public addresses, without redirects, in at most 5 seconds and 64 KB.
