# Logging

Log with `std.Log`. Fields go after the message:

```blood
std.Log.info("Job done", [.Str("jobId", id), .Uint("rows", n)])
```

In production a line is JSON, for a log collector. Elsewhere it is a short line for you to read.

```json
{"level":"info","time":"2026-01-02T03:04:05.678Z","service":"todo","env":"production","reqId":"5f0c..","method":"POST","url":"/api/v1/jobs","jobId":"j1","rows":3,"msg":"Job done"}
```

Info and below go to stdout, warnings and errors to stderr.

- **Requests.** Everything logged while a request is handled has its `reqId`, `method`, `url`, `userAgent` and `ip`. The answer carries the same id as `X-Request-Id`; a caller may send its own in that header. Work you `fork` doesn't get these fields: pass on what you need.
- **Your own context.** `let span = std.Log.span_at(.Error, "app", .None, "import", [.Str("file", name)])` puts its fields on every line until `span.end()`. A span is only opened if its level is written, hence `.Error`.
- **Secrets.** A field named `password`, `secret`, `authorization`, `cvc`, `cvv`, `cardNumber`, `totp` or `otp` is written as `[REDACTED]`. Only the field's name is looked at, so don't put a secret in a message. To clean every text, write a layer for `groot.logging.Scrubber` and provide it in `main.blood` in place of `Scrubber.None`.
- **Timing.** `groot.logging.performance("import", ms)` logs how long something took.

| Variable | |
| -------- | - |
| `LOG_LEVEL` | `trace`, `debug`, `info`, `warn`, `error` or `silent` (nothing at all, errors included). Default: `info` in production, `debug` in development, `silent` in tests |

## Sending logs to a collector

Set an endpoint, and the same lines also go to an [OTLP](https://opentelemetry.io/docs/specs/otlp/) collector over HTTP: Grafana, OpenObserve, the OpenTelemetry Collector and others.

```sh
OTEL_EXPORTER_OTLP_ENDPOINT=https://collector.example.com
OTEL_EXPORTER_OTLP_HEADERS="Authorization=Basic dXNlcjpwYXNz"
```

| Variable | |
| -------- | - |
| `OTEL_EXPORTER_OTLP_ENDPOINT` | the collector. `/v1/logs` is added to it |
| `OTEL_EXPORTER_OTLP_LOGS_ENDPOINT` | the full address for logs, used as it is |
| `OTEL_EXPORTER_OTLP_HEADERS`, `.._LOGS_HEADERS` | `name=value,name=value`. Both are sent; for the same name the logs one wins |
| `OTEL_EXPORTER_OTLP_COMPRESSION`, `.._LOGS_COMPRESSION` | `gzip` or `none` |
| `OTEL_EXPORTER_OTLP_TIMEOUT`, `.._LOGS_TIMEOUT` | milliseconds one export may take. Default: 5000 |
| `OTEL_LOGS_EXPORTER` | `none` turns export off |
| `OTEL_SERVICE_NAME` | the service's name. Default: the app's name |
| `OTEL_RESOURCE_ATTRIBUTES` | more about the service: `deployment.environment.name=production` |

A mistake in these turns export off with a warning at the start; the app still runs. Logs are sent as protobuf: `http/json`, gRPC and custom certificate files (`OTEL_EXPORTER_OTLP_CERTIFICATE`) are not supported.

What to expect:

- Logging never waits for the collector. A line goes in a queue, and a task sends the queue every two seconds.
- When the collector is down, the app says so once on the console and goes on trying, after 1, 2, 4 and up to 60 seconds. The queue holds 2,048 lines. New lines are left out of the export while it is full, never of the console, and the app logs how many.
- When the app stops, it sends what is left. That can take about five seconds with a collector that doesn't answer.
- Texts over 8 KiB are cut for the export, and a line's fields after the 128th are left out.
