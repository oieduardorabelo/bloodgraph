# bloodgraph_checkpoint.file

Saves runs in files. Needs only `std.sys.Fs` and `std.sys.Clock`.

```blood
provide { bloodgraph_checkpoint.file.Open("runs", .{ retention: .All }) } { .. }
```

`Open(root, options)` serves `Checkpointer`, `TaskJournal` and `History`. `options` is `bloodgraph_checkpoint.Options`: `max_bytes`
per payload (16 MiB) and `retention` (`.Latest`).

- Each file is one JSON line and then the payload, with a checksum over both.
- Every commit is flushed before it returns. A lock file guards each key.
- Many threads and processes on one machine can share a root. Network disks are not supported.
- Files are not encrypted. Keep the folder private.

## Verification

```sh
blood test pkg/bloodgraph_checkpoint/file
```
