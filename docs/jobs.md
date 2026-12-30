# Background jobs

A job is work that runs after the answer has gone out: an email, a cleanup, a report. Jobs are rows in SQLite, so they survive a restart. Admins see them at `/jobs`.

## Add a job

Write a function, then give it a name in the app's `groot.jobs.Handlers` layer (`app/src/todos/jobs.blood`):

```
pub layer Jobs: groot.jobs.Handlers needs { sql.Db, std.sys.Clock, std.Log } {
    fn names() -> Vec<str> { ["todo-cleanup"] }
    fn run(job: groot.jobs.Job) -> str fails { groot.jobs.Failed, sql.Error } {
        match job.name {
            "todo-cleanup" => groot.jobs.output(clean_up(job)?),
            _ => fail groot.jobs.unknown(job),
        }
    }
}
```

In a job, `job.payload<T>()?` reads its data, `job.info("message", [.Int("n", 3)])` writes to its log, and `fail groot.jobs.failed("why")` ends the try.

`main.blood` provides the layer with `groot.jobs.Wake.Live` and `groot.jobs.Runner`. Tests that don't run jobs provide `groot.jobs.Off`. Tests that do call `groot.jobs.run_due()`.

## Queue it

```
let id = groot.jobs.add("todo-cleanup", Cleanup { days_to_keep: .Some(45) }, delay_seconds: 60)?
```

| Option | What |
| ------ | ---- |
| `priority` | Higher runs first. 0 unless given |
| `delay_seconds` | Wait this long before the first try |
| `retry_limit`, `retry_delay_seconds` | Tries after the first, and the wait before them. The wait doubles each time, up to a day |
| `singleton_key` | While a job with this key waits or runs, adding another returns that one |

## Run it on a schedule

```
let _ = groot.jobs.schedule("todo-cleanup", "0 3 * * *", timezone: "Europe/Paris")?
```

A name has one schedule. Expressions have five fields, or six with seconds first, and `@daily` and its kind work. Times missed while the app was down give one job, not many. Without a time zone the app's own is used.

Zones are read from `/usr/share/zoneinfo`: install `tzdata` in a small container image.

## When things go wrong

- **A job fails:** it is tried again, then marked failed. The runner goes on.
- **The app dies:** its jobs stay active. After `active_timeout_ms` they count as a failed try and run again, so **a job can run twice**: write it so that this does no harm.
- **A job hangs:** nothing can stop it from outside. It keeps one of the `batch_size` places until the app restarts.
- **A trap** (an index out of range, an overflow) ends the whole app, not just the job. Check data before you use it.

## Settings

In `Config.jobs`:

| Setting | Default | What |
| ------- | ------- | ---- |
| `enabled` | `true` | Run jobs in this process |
| `poll_ms` | 5000 | How often to look for due jobs. One queued by this process starts at once |
| `batch_size` | 10 | Jobs at the same time, 64 at most |
| `retry_limit` | 3 | For jobs that don't say |
| `retry_delay_ms` | 60000 | For jobs that don't say |
| `active_timeout_ms` | 300000 | When a job whose process died is tried again |
| `keep_completed_days` | 7 | Completed and cancelled jobs are deleted after this. Failed ones stay |
