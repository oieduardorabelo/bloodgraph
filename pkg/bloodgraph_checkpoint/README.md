# bloodgraph_checkpoint

The contract between a workflow and its saver. It needs only `.Clock`, for the save time.

| Service | Holds |
|---|---|
| `Checkpointer` | The latest state per key, its save time, and the list of threads |
| `TaskJournal` | Results of parallel tasks that wait for their join, and failed tries |
| `History` | Old revisions, with `Retention.All` |
| `Store` | Data that many threads share, by path and name |

- Layers for tests: `Checkpointer.Memory`, `History.Memory`, `TaskJournal.Memory`, `Store.Memory`, and `Disabled` and `Faulty` layers.
- `crash_sweep` with the bundle `CrashTest` kills a run before and after every save and compares the ends.
- The savers need a `std.sys.Clock` from your app, for the save time. Tests can use `std.sys.Clock.Fixed`.
- `Codec` checks format, size, graph and versions before it reads a state.

## Choose a saver

| | [`bloodgraph_checkpoint.file`](file/) | [`bloodgraph_checkpoint.sqlite`](sqlite/) |
|---|---|---|
| Good for | Files you can look at | One file, faster commits |
| `Store` | Yes, a search reads all items | Yes |
| Extra dependency | None | Blood's own `bsqlite`, which is young |
| Time per small step on one laptop | About 9 ms | About 6 ms |

- Both work for many threads and processes on one machine, but not on network disks.
- Both check a checksum whenever they read a save and refuse damaged data.
- `Retention.Latest` keeps no older saves. A switch from `Retention.All` leaves the old ones on disk, and what `.Latest`
  replaced stays missing from the history.

A new saver runs the `check_*` functions of [`bloodgraph_checkpoint.contract`](contract/) from its own
tests: all of [contract.blood](contract/contract.blood) and, on a disk, [power_loss.blood](contract/power_loss.blood). An app does not
need this package.

## Rules

- **Key.** A thread ID and the path of nested graph names. Bind the user or tenant outside, in the layer.
- **Commit.** Compares the expected revision and writes in one operation. Two writers from the same parent cannot
  both succeed. On `Conflict`, reload before you decide.
- **Retry.** The same write ID with the same bytes returns the first revision while it is the head. After
  `CommitUnknown`, repeat the same commit. Never repeat a model or tool call to fix a storage error.
- **Store.** An item remembers its last 16 write IDs. A known one changes nothing and returns its first revision, also with another
  value, so a repeated step writes once. `next_kept` has all rules, for every store.
- **Payload.** Opaque bytes with a format name. The [codec](codec.blood) checks format, size, graph,
  versions and state. The app checks the state against the replayed route.
- **Secrets.** Saves are not encrypted. Keep credentials out of the state.
- **Delete.** Revision numbers never go back, so a late writer cannot fit a recreated key. `delete_thread` removes the
  thread with child graphs, history and task results. Stop its workers first: a result saved after the delete stays on disk.

## Verification

```sh
blood test pkg/bloodgraph_checkpoint
```
