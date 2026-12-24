# bloodgraph_checkpoint.file

Saves runs in files. Needs only `std.sys.Fs` and `std.sys.Clock`.

```blood
provide { bloodgraph_checkpoint.file.Open("runs", .{ retention: .All }) } { .. }
```

`Open(root, options)` serves `Checkpointer`, `TaskJournal`, `History` and `Store`. `options` is `bloodgraph_checkpoint.Options`: `max_bytes`
per payload (16 MiB) and `retention` (`.Latest`).

- Each file is one JSON line and then the payload, with a checksum over both.
- Every commit is flushed before it returns. A lock file guards each key, and one guards the whole `Store`.
- `Store` keeps one file per item in the folder `store`. `get` reads one file, `search` and `spaces` read all. A deleted item
  keeps a small file with its last writes.
- Many threads and processes on one machine can share a root. Network disks are not supported.
- Files are not encrypted. Keep the folder private.

## Verification

```sh
blood test pkg/bloodgraph_checkpoint/file
```
