# Design

How BloodGraph works and what it promises. To use it, start with the [guide](guide.md).

`bloodgraph` decides which node runs next and never runs one. `bloodgraph_runner` runs the handlers and saves.
`bloodgraph_checkpoint` is the contract between the runner and a [saver](../pkg/bloodgraph_checkpoint/README.md).

## Promises

1. The next step starts only after the state, the route and any open pause are saved together.
2. A failed save is repeated. The handler is not.
3. In a durable run each execution has one key, `Ticket.key`. It is the same after a restart, and no other execution has it, also
   not in a new save file. This needs a new `id` for each `start`. A copied save breaks it, see [Keys](#keys).
4. Two processes cannot both save the next step of a run. The second one gets `Conflict`.
5. Damaged data, or data of another graph or version, is refused. It is never read as missing.
   Two cases cannot be seen. When the folder of a run, or the only file in it, is gone, the file saver takes the run as new.
   When the place of a saved task result is damaged, such as its file name or its row key, the task runs again with the same key.

An effect can still run twice: when the process dies after the effect and before the save. The service that gets the effect
must use the key to ignore the repeat. For a service that cannot, see [Claims](#claims).

## Keys

`Ticket.key` holds the run, the thread, the path of the child graph, the last saved revision and the task. The run is the `id`
that `start` got. It is saved as `Progress.run`, so every later process finds it.

- **Same run:** `resume`, `again`, `migrate` and all child graphs keep it. When only the save of a child from `enter` gets lost, the
  child repeats its effects with the same keys. One from `enter_again` counts its turns from the start again, so a later turn can get
  the key of an old one.
- **Other run:** a child or a question that another run left is refused with `Incompatible`, so an old approval never counts for a new
  run.
- **New run:** each `start` and each `fork`.
- **Saver keys do not hold it.** So a thread has the same place in every save file.

Two limits that the library cannot see:

- **A fixed `id`** gives the same keys again after the save file is lost. The two files do not know each other.
- **A restored backup** is the same run at an old revision. When its next step has other content than the first time, the effect has an
  old key, and the service ignores it. `fork` gives it new keys.

## Why there are no durability modes

LangGraph lets you save while the next step runs, or only at the end. Here that would break promise 3. The key holds the last
saved revision. If a step is lost and runs again with another result, the next effect would have an old key and new content,
and the service would ignore it.

For less saving, put cheap pure work in one handler, or run a small graph with `run_ephemeral` inside a handler.

## Saved route

A save holds every outcome of the current turn, and a hash of all places on the way. `resume` replays the outcomes once, without
handlers, and compares the hash. This proves that the route is legal in this graph and goes through the same nodes. After that the run keeps its place in memory and each step only moves it. Each save still contains the whole route,
so saves of a very long run grow. A new turn starts with an empty route.

| Change of the graph | A saved run |
|---|---|
| A node or edge that the run did not reach | Continues |
| An edge, name or task order on the way, or the tasks where it stands now | `Incompatible`, use `migrate` |
| Any change, when the turn is finished | Continues, because a new turn starts a new route |
| Another step limit | The turn keeps the old one, the next turn gets the new one |

- `start_at` saves the entry node, so a run never claims steps that it skipped.
- Node IDs and branch labels are part of a save. Titles are not.
- A changed handler is not visible in a save. Raise a version in the codec `Identity` when old runs must not continue.

## Parallel tasks and crashes

A worker calls `record` right after its work. That saves the result in the
[TaskJournal](../pkg/bloodgraph_checkpoint/journal.blood) under the revision all siblings started from.
After a restart `open` loads those results and only the rest runs. The join saves state and route in one
commit, and the next `open` drops results of older revisions.

| Crash point | After the restart |
|---|---|
| Before the effect | The task runs once. |
| After the effect, before `record` | The task runs again with the same `Ticket.key`. The external service must use the key to ignore the repeat. |
| After `record`, before the join commit | A task with a saved result does not run. The other tasks run. After a failed save the task may run again: the observer hears of it. |
| After the join commit | The run continues at the join node. |

## Failed tries

A failure cannot go into the save of the run, because a new revision would change `Ticket.key`. So the `TaskJournal` keeps one
note per task: count, time, reason, and the ID of the try. A repeat for the same try does not count again.

A note is best effort. When it cannot be saved, the app still gets the real error of the task. The first failure at a newer
revision drops the older notes, and so do `open` and a delete. The runner never decides anything from a note.

## Child graphs

The key of a child is the key of its parent plus node, index, parent revision and name. So equal names under other parents,
workers or visits never meet.

A parent that waits for a child saves nothing. A new parent revision would give the child a new key, and the parent could not
find it again.

The key of a child from `enter_again` has only its name after the key of the parent, so all steps find the same one. The danger is
a crash after the turn of the child and before the save of the parent. So the first save of each turn holds the input and the
**caller**: task and parent revision. One key is enough for the whole life of the parent.

| Last caller | Result |
|---|---|
| This task of this step | Continues that turn, or finds its result |
| An older step, turn finished | New turn |
| An older step, turn open | `NotFinished` |
| Another task of this step | `Shared` |
| A newer step | `Conflict`, because this process is late |

A fork has another key, so its children start with an empty memory.

`Snapshot.tasks` finds children by their keys and callers. The state type of a child is unknown there, so it reads only the open pause of
its save.

## Questions

`ask` saves a question next to the run, under the key that a child graph of the step would have. So the parent saves nothing and
keeps its key, and siblings go on. A question has one save for each time it is asked and one for each answer. Its ID depends on
the save before it, so a late answer never fits a newer question.

## Claims

No library can know if an effect happened before a crash. `claim` makes sure that the step learns that it **may** have happened.
The claim is saved next to the run before the effect. The parent saves nothing, so its key stays.

| Crash | Next run |
|---|---|
| Before the claim is saved | `Mine`. Nothing happened. |
| After the claim, before the effect | `Unsure`. One check too many, but safe. |
| After the effect, before the save of the step | `Unsure`. This is the case that we want. |
| After the save of the step | The step does not run again. |

- **Proof:** only a confirmed save of the step, or `record` in a worker, ends a claim. The claim stays on disk until
  `prune_children`, so a late process with an old ticket gets `Unsure` and never `Mine`.
- **Owner:** each call has its own write ID, so two processes that claim at once cannot both get `Mine`.
- **Number:** the revision of the claim. `claim_or_ask` puts it into the name of its question. An answer "repeat" is for one number. When the repeat also dies, the next doubt has a new
  number and needs a new answer.
- **Place:** below the visit of the step, with `claim@` before the name. So a claim never meets a question or a child of that name.
- **Delete:** parents go before children, so a delete that stops halfway never leaves a run without its claims.
- **Pause:** `.Pause` saves the run and gives the step a new key, so the claim would be lost. The runner refuses it with `Claimed`.

Limits:

- **Two living processes.** `Unsure` can mean that another process does the effect right now. Stop it before you allow a repeat.
  The refusal of `.Pause` also cannot see a claim that another process saves at the same moment.
- **`migrate` and `fork` start without claims.** Look at `open_claims` first.

## Tests

| Command | What it checks |
|---|---|
| `make test-graph` | `bloodgraph` only |
| `make test-crash` | Kills a real program at random moments, and lets three processes race on one run, on both savers |
| `make test-watch` | A watchdog restarts a real program that hangs, and gives up on a step that always hangs, on both savers |
| `make soak` | Random workflows with failing saves, crashes and two simulated processes. An independent model predicts the end. |
| `make verify` | Lint, all tests and everything above |

The saver tests also simulate a power loss before every write, flush and rename (`check_power_loss`). They cover three cases:
the power goes at once, or only the process dies and another one first reads the save or repeats the step. The recovery itself
is not cut again. The simulator keeps every new folder, so a lost folder is not tested. A real disk that lies about its flush
is not covered.
