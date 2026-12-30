# File storage

A file browser's API at `/api/v1/storage` and a `groot.storage.Store` service for your own code. Files live in a folder on disk or in an S3 bucket. The environment chooses, and nothing else changes.

Every signed-in user sees the same files. If your users must not see each other's, don't show them these routes: write your own over `Store` and put the user's id in front of every key.

## Settings

| Variable | Default | |
| -------- | ------- | - |
| `STORAGE_DRIVER` | `local` | `local` or `s3` |
| `UPLOADS_DIR` | `local/uploads`; in production `uploads` beside the database | the folder, for `local` |
| `AWS_DEFAULT_S3_BUCKET` | | required for `s3` |
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` | | required for `s3` |
| `AWS_SESSION_TOKEN` | | for temporary credentials |
| `AWS_REGION` | `us-east-1` | R2 wants `auto` |
| `AWS_ENDPOINT_URL_S3` or `AWS_ENDPOINT_URL` | AWS | the URL of R2, MinIO and others |
| `AWS_S3_FORCE_PATH_STYLE` | `true` with an endpoint, or a bucket with a dot in its name | `true` for `host/bucket/key`, `false` for `bucket.host/key` |

`max_upload_bytes` (100 MiB) limits one upload, and `rate_limits.storage` and `rate_limits.upload` how often each address may call. They are in the app's `configure`.

## Routes

| | |
| - | - |
| `GET /files?folder=` | one folder: folders first, then files |
| `POST /files/upload` | a form with up to 50 `file` parts and a `folder` |
| `GET /files/download?filePath=` | the file. Takes `Range` |
| `PUT /files/rename` | `{oldPath, newPath}` |
| `DELETE /files` | `{filePaths}` |
| `POST /folders` | `{folderPath}` |
| `GET /folders/download?folderPath=` | the folder as a ZIP. No path: everything |
| `DELETE /folders/{path}` | the folder and all in it. Escape the slashes or not |

HTML, SVG, XML and JavaScript are always sent as attachments, so an uploaded page can't act as the person who opens it.

## In your code

```blood
pub fn save_report(id: i64, pdf: [u8]) needs { groot.storage.Store } fails { groot.storage.Error } {
    groot.storage.Store.put("reports/$id.pdf", pdf, "application/pdf")?
}
```

`Store` also has `head`, `get`, `get_range`, `list`, `copy` and `delete`. In a route, turn an error into an answer with `catch { e => fail e.refusal() }`. Tests provide `groot.storage.Store.Memory`.

## Good to know

- **Memory:** a request and its answer are held in memory, so an upload is refused before its body is read unless the sender is signed in. One answer carries 256 MiB at most, or `max_upload_bytes` if that is more. A larger file needs `Range`, and a larger ZIP is a 413. Making a ZIP takes twice its size for a moment.
- **ZIPs from S3** fetch one file after another, so thousands of files take a while.
- **On disk**, symbolic links are ignored, and a file's type comes from its name. Let only the app write to the folder.
- **Folders** exist while something is in them. An empty one holds a `.keep` file.
- **Rename** copies, then deletes. If the delete fails, both files are there.
- **Folder delete** is `DELETE /api/v1/storage/folders?folderPath=docs/`, not groot's `/folders/docs%2F`: Blood refuses that path. `web/scripts/sync-groot.sh` makes the same change in the UI.
