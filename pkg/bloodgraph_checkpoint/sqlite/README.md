# bloodgraph_checkpoint.sqlite

Saves runs in one SQLite 3 file with Blood's own `bsqlite`.

```blood
provide { bloodgraph_checkpoint.sqlite.Open("runs.db", .{ retention: .All }) } { .. }
```

`Open(path, options)` serves `Checkpointer`, `TaskJournal`, `History` and `Store`. `options` is `bloodgraph_checkpoint.Options`: `max_bytes`
per payload (16 MiB) and `retention` (`.Latest`).

- WAL mode with a full flush on each commit. Each row has a checksum.
- Reads flush too, so a save that was read cannot disappear in a power loss.
- `View(path, options)` only reads and does not flush, for lists on a screen. With 100 threads a list of all open questions took 0.16 s in place of 2.4 s on one Mac.
  What it shows can disappear in a power loss, so do nothing outside because of it. A write fails with `Disabled`.
- Many threads and processes on one machine can share the file. When it stays busy for about ten seconds, a call fails with
  `Unavailable`. Network disks are not supported.
- A file of another program or version fails with `Incompatible`.
- The file is not encrypted. Keep its folder private.

## Verification

```sh
blood test pkg/bloodgraph_checkpoint/sqlite
```
