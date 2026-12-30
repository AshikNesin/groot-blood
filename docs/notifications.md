# Notifications

`groot.notify` sends a push message to your own phone through [Pushover](https://pushover.net).

```blood
groot.notify.send(title: "Import finished", message: "3,120 rows", url: "https://app.example.com/imports/7")?
```

It answers `true` when the message went out and `false` when Pushover isn't set up. It fails with `groot.notify.Failed { reason }` when Pushover refuses the message or can't be reached. It waits for the answer, 15 seconds at most, so send from a job or a `fork` if a user is waiting.

| Field | |
| ----- | - |
| `title`, `message` | the text |
| `priority` | -2 (no alert), -1 (quiet), 0, 1 (ignores quiet hours) or 2 (repeats every minute for an hour until you confirm it) |
| `url`, `url_title` | a link under the message, and its text |

| Variable | |
| -------- | - |
| `PUSHOVER_USER_KEY` | your key, on Pushover's front page once you sign in |
| `PUSHOVER_API_TOKEN` | the token of an application you make there |

With both set, a production server also sends "Server started" each time it starts. If that fails, it logs a warning and carries on.

In tests, use `http.Client.Stub`, as `groot/notify/notify_tests.blood` does: nothing leaves your machine.
