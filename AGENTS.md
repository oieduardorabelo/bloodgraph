# BloodGraph

Durable graph workflows in Blood. **Goal:** a run killed at any moment continues with the correct state, and every external
effect has a key that makes a repeat safe.

**Direction:** the abilities of LangGraph, made for Blood and safe after a crash. Not its API. `docs/roadmap.md` lists per domain
what is done and what is missing.

**Scope:** the graph core, the runner and the file and SQLite savers. Models, tools, messages and agents belong in other
repositories. Do not start another roadmap item unless the user
asks. `examples/agent` is only an example with a fake model.

## Route

| Task | Read |
|---|---|
| Write Blood | `blood guide`, `blood guide std`, `blood guide traps` |
| Names and style | `blood guide naming`, `blood guide style` |
| Use the library | `docs/guide.md`, `examples/` |
| Change routing, joins, child graphs or forks | `docs/design.md` |
| Change or add a saver | `pkg/bloodgraph_checkpoint/README.md`, `pkg/bloodgraph_checkpoint/contract/` |
| Failure policies: timeout, retry, lost worker, graceful stop | `pkg/bloodgraph_runner/recipe_tests.blood` |
| Restart a hung process | `apps/crash-test/watchdog.blood` |
| What is done and open | `docs/roadmap.md` |

Do not guess a name or signature. Ask the compiler:

```sh
blood map --sig 'bloodgraph_runner.*'           # list a package
blood show bloodgraph_runner.Workflow.run       # source and docs of one item
blood show --callers bloodgraph_runner.Ticket   # who uses it
```

## Workflow

```sh
export PATH="$PWD/.blood/bin:$PATH"                       # Blood 0.0.20
blood pkg fetch                                           # once, needs network
blood test pkg/bloodgraph_runner -k 'part of the title'  # inner loop
blood check && make lint                                  # after an edit
make -j3 verify                                           # before a commit, about one minute
```

- Test and lint targets are paths, `pkg/bloodgraph`, not package names.
- `make lint` also runs [bandage](https://github.com/anveld-dev/bandage) when it is on the `PATH`. `bandage.toml` holds the package boundaries.
- Run one `blood test` at a time. A second one stops the first (`superseded`).
- After a change of an example graph or of `svg`, run `make graphs`.
- Build targets are namespaces, `crash_test.main`.
- A new behavior needs a test. A rule for savers belongs in `contract.blood`, so that all savers must pass it.
- After a change in the runner or a saver, break the new rule on purpose once and see a test fail. Then restore it.

## Invariants

- **Save before continue.** State, route and open pause are one record. No handler starts before that record is confirmed.
- **Never run a handler to fix a save.** After a failed save repeat the same commit.
- **`Ticket.key` is stable.** In a durable run the same execution has the same key after a restart, and no other
  execution has it, also not in a new save file. It holds `Progress.run`, the `id` of `start`, and the parent revision. Only `start`
  and `fork` make a new run.
- **A waiting parent saves nothing.** A new parent revision would give its child a new key, and the child would be lost.
- **Revisions only grow for a key,** also after a delete. A late writer must never fit.
- **The first write with an ID wins** in `Store`, also after other writes and a delete.
- **The first task result wins.** Joins apply updates in declared task order, never in completion order.
- **Refuse, do not repair.** Damaged or foreign data fails with `Corrupt` or `Incompatible`. It is never read as missing.
- **`bloodgraph` has `caps: []`, and `bloodgraph_runner` and `bloodgraph_checkpoint` have only `.Clock`.** Only `bloodgraph_runner` imports the
  other two. An outside app must grant each capability by hand, and the compiler checks also what the app does not use.
- **Change of a saved format:** raise its version (`FORMAT`, `VERSION`). There is no backward compatibility before 1.0, so
  delete the old path.

## Style

- Follow Blood. The main error of a package is `Error`. Layers are `Service.Impl`, or `Open(path, options)` for a saver.
  Child packages have dots and exist only at a capability or dependency boundary.
- Write `pub` or `priv` on every item. A bare item is public today. A `priv` method is private to its file, so share a
  helper between files as a `priv fn`.
- One set of states is one enum. Match every case by name.
- Every package starts with `bloodgraph`. `_` is a sibling, like `bloodgraph_runner`, and `.` is a child, like `bloodgraph_checkpoint.file`.
- Write package names as code: `bloodgraph`, `bloodgraph_runner`. BloodGraph is only the project name.
- `///` only for what the name and type do not say. No comments that repeat the code.
- Simple, short English in docs and messages.
- Code, tests and tools are in Blood. `Makefile` only calls `blood` and the built programs.

## Traps

- `run<Tag, State, Failure>` needs its type arguments. Use `std.tasks.NoError` when a handler cannot fail.
- A library cannot send a caller's closure to other threads. That is why the app calls `par_map` on a batch.
- The `id` of `start`, `resume` and `fork` must be new each time a run is opened. A reused one can fail with `WriteIdReused`, but in a new save file it
  silently repeats old keys.
- `bsqlite.Database.query` refuses a `PRAGMA`. Use `returning`.
- A function cannot provide a `priv layer` of another file. The compiler only says `unsupported construct: provide`. Make it
  `pub`. Tests can use it.
- A value made from a read-only generic parameter counts as borrowed, also after `.clone()`. If you must change it, take the
  parameter with `move`.
- `std.sys.Process.run_status` reports a timeout as `IoError` with kind `TimedOut`.

## Limits

- Tests run offline. Never add a test that needs a network or a key.
- Keep keys, prompts and saved runs out of commits.
- Commit each working step separately. Do not push, tag or publish unless the user asks.
