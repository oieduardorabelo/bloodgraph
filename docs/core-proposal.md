# Proposal: the core step

Steps 1 to 3 are built, the rest is not. This covers the core items of the [roadmap](roadmap.md). When it is done, the rules move to [design.md](design.md) and
this file goes away.

## The rule behind all of it

`Ticket.key` holds the revision of the run. So nothing that happens during a step may save the run itself, or the key changes
and a service cannot ignore a repeat. Questions, answers, errors and the memory of a child must live next to the run, not in it.

## 1. Questions with data, also from a worker

A question becomes a small child run of the step. Its state is the question and the answer.

```blood
match w.ask<Step, Purchase, Approval>(ticket, "approve", Purchase { item, cents })? {
    .Open(pause) => ticket.wait([pause]),        // in a single node: (s, .Wait([pause]))
    .Answered(a) => w.record(ticket, [..]),
}

// in any process, with a question from `open_questions`
w.reply<Step, Purchase, Approval>(question, Approval { by: "Ada", yes: true })?
```

- A single node and a worker ask in the same way. One node can ask several questions, by name and in any order.
- The parent saves nothing, so its key stays. `open_questions`, `Snapshot.tasks` and `prune_children` already work with children.
- The first answer counts: another one gets `WrongPause`.
- After a wrong answer, `ask_again` opens it again with new data and a new pause ID.
- `.Pause(name)` stays for a plain yes or no with the data in the state.
- **No change of the save format.** A schema of the answer waits for tools, which need the same thing.

## 2. A saved route that survives a changed graph

Today a save holds the whole graph, and any change makes it `Incompatible`. New: it holds a hash of the nodes it went through and
of the place where it stands. `resume` replays the route on the new graph and compares each place.

| Change | Result |
|---|---|
| New node or edge that the run did not reach | Continues |
| Another edge or name on the way it already went | `Incompatible`, use `migrate` |
| The tasks of the parallel step where it stands | `Incompatible` |
| Any graph change, but the run is finished | Accepted, because a new turn starts a new route |
| Another step limit | The turn keeps its old limit. The next turn gets the new one. |

- Saves get smaller, because the graph is not in them. The way is one hash and does not grow.
- A new meaning of the same graph stays your decision: raise a version in `Identity`.

## 3. Start at a node

`w.start_at(key, id, state, "pay")` starts a new run at a node. The save holds the entry, so the history shows that the run began there
and never claims that earlier steps ran. A task of a fan-out cannot be an entry. The next turn starts at `START` again.

With `recall` this also covers "go on from an old state, but skip a step".

## 4. A child that remembers

`child.enter_again(ticket, name, first, update, consistent)` uses one key per name for the whole life of the parent run, and not one per visit. `first`
is the state before the first visit. Each visit is a new turn with `update`.

The danger is a crash after the turn of the child and before the save of the parent. The parent runs again and must not start the
turn twice. So the child saves its **caller**: task and revision of the parent.

| The child was last called by | Result |
|---|---|
| This same step | Continue that turn, or take its result |
| An older step, and it is finished | New turn |
| An older step, and it is not finished | `NotFinished` |
| Another task of the same parallel step | `Shared`. Give each task its own name. |
| A newer step | `Conflict`: this process is late |

A fork gets a new thread, so its children start empty.

## 5. Why a step failed

The task journal gets one more operation, `note`. It keeps one note per task: how often it failed, when, and a reason.

- `Snapshot.tasks` shows `Failed { count, at, reason }` instead of `Open`. A retry can already run, so it means "the last try
  failed".
- The runner counts by itself. The reason is only there when the app gives one, because an error text can hold private data.
- A lost note never fails a run and never hides the real error. A killed process leaves no note.
- `Workflow.run` then needs `TaskJournal`. Our savers already provide it in the same layer.

## Not a core change

- **Long parallel branches:** a worker that runs a child graph already does this. Each branch has its own length and saves, and the
  join waits for all. It needs a recipe.
- **Different workers in one fan-out:** the worker looks at its item and picks the work. It needs a recipe. The diagram shows one
  node.

## Order

| Step | Changes |
|---|---|
| 1. Questions | Nothing saved changes |
| 2. Route and `start_at` | Save format `v3` |
| 3. Child that remembers | Also `v3`, so right after step 2 |
| 4. Failures | Tables of both savers, and the saver contract |
| 5. Two recipes | Nothing |

Runs saved by the current version cannot continue after step 2, and all saves in SQLite are refused after step 4.

Each step gets a crash test at every save, a place in the random workflows, and one rule broken on purpose. New saver rules go into
`contract.blood`.
