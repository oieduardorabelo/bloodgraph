# Guide

Three programs show most of this: [refund](../examples/refund/main.blood) waits for a person,
[wordcount](../examples/wordcount/main.blood) works in parallel, and [agent](../examples/agent/main.blood) streams a fake model.
Every signature: `blood map --sig 'bloodgraph_runner.*'`.

## Build a workflow

1. Add nodes and edges to a `StateGraph`. `compile` finds missing routes, unreachable nodes and dead ends.
2. `link` pairs each node with a variant of your own enum.
3. Put both in a `Workflow` with a `Codec`, a step limit, and the fields that parallel tasks write.

Node and branch names are text, because they are part of each save. Keep a name that you use twice in a constant. A wrong branch
fails that step, and nothing of it is saved.

`START` can lead to one node or to a `.Fixed` fan-out. To choose the way in, or to count workers, make the first node decide.

The codec `Identity` holds the graph name and three versions. Raise one when old runs must not continue.

## Start and continue

```blood
let run = w.resume<Step, Job>(key, invocation) { _ => true } catch {
    bloodgraph_runner.Error { kind: .Missing } => w.start(key, invocation, Job { files: files.clone() }),
    _ => ?
}
```

- `key` names the place of the run. `invocation` must be new each time you open a run, for example 16 random bytes.
  The one of `start` becomes a part of every `Ticket.key`. **A fixed text repeats keys** when the save file is new, and nothing tells you.
- The closure can compare the saved state with its route. Return false to refuse the save.
- `run` continues until the end, a pause, a fan-out or a stop, and returns a `Status`.
- After `Unavailable` or `CommitUnknown` from the saver, call `run` again. After `Conflict` another process went on, so `resume` first.
- Every call of `bloodgraph_runner` fails with one type, `Error { kind }`. `kind` also holds an error of the saver, `.Save(e)`, or of
  the graph, `.Graph(e)`. So one arm is enough for all, next to the errors of your own handler:

```blood
w.run<Step, Job, Offline>(mut run) { t, s => work(t, s)? } catch {
    Offline {} => retry_later(),
    bloodgraph_runner.Error { kind: .Save(.Conflict) } => stop("another process works on this run"),
    bloodgraph_runner.Error { kind } => stop(message(kind)),
}
```

A handler gets a `Ticket` and the state. It returns the next state and a reply: `.Next(outcome)`, `.Pause(name)`,
`.Wait(pauses)` or `.Stop`. Send `Ticket.key` with every external effect, see [Effects](#effects-that-must-not-repeat).
`Ticket.steps_left` tells a loop when to end by itself, before the limit stops the run.

## Wait for a person

Reply `.Pause(name)` before any effect. The run stops with `Status.Paused(pause)`. Later, in any process:

```blood
if run.pause() is .Some(pause) {
    run.answer(pause) { s => s.decision = if command == "approve" { .Approved } else { .Denied } }?
}
```

The paused node then runs again and sees the new state. Each pause has a new ID. When one run can ask more than
once, show `pause.id` with the question and get it back with the answer. An answer with only the name of the run could be late and
approve the next question. [agent](../examples/agent/main.blood) does this.

- **Wrong answer:** the node looks at it and replies `.Pause` again, with a hint in the state. The new question has a new ID.
- **Who waits:** `open_questions(key)` lists the open questions of a run and its children. It needs no workflow, so you can
  call it for every thread in `Checkpointer.threads()`. With many threads in SQLite, do this in a `provide` with
  `bloodgraph_checkpoint.sqlite.View`, which is much faster. To answer a question, use `Open`.
- **Breakpoints:** a wrapper around your handler replies `.Stop` before or after the nodes you choose. Look at the state, then
  run on.

[question_recipe_tests.blood](../pkg/bloodgraph_runner/question_recipe_tests.blood) has the code for the first and the last.

### Ask with data

`ask` works in every node and worker, and the question and its answer are your own types:

```blood
match w.ask<Step, Purchase, Approval>(ticket, "approve", Purchase { item, cents })? {
    .Open(pause) => ticket.wait([pause]),   // in a single node: (s, .Wait([pause]))
    .Answered(a) => w.record(ticket, [bloodgraph.Write { field: "approvals", value: a }]),
}
```

In any process, `open_questions(key)` finds the question, `w.question` reads its data and `w.reply` answers it. Then run the
workflow again. In a batch that still runs, call `wake` first.

- The step runs again from its start, so do no effects before `ask`.
- One step can ask several questions. Give each its own name, also different from the names of its child graphs.
- The step checks the answer. While it does not fit, `ask_again` takes the wrong answer and puts a new question with new data.
  Use a loop, because another process may have a newer answer already.
- The first answer counts. After a failed save repeat `reply`: the same answer again changes nothing.
- Use `.Pause` when a name is enough and the answer belongs in the state.

See [question_tests.blood](../pkg/bloodgraph_runner/question_tests.blood).

## Effects that must not repeat

Send `Ticket.key` with each effect when the service can use it. When it cannot, for example a shell command, `claim_or_ask` right
before the effect. After a crash in the middle it asks a person:

```blood
let permit = w.claim_or_ask<Step, str, Verdict>(ticket, "pay", "Did the bank pay?") { v => v == .ItDidNot }?
match permit {
    .Mine { .. } => pay(s)?,
    .Waits(pause) => return (s, .Wait([pause.clone()])),
    .Refused(_) => (),                         // the person says that it happened
    .Taken => return (s, .Stop),               // another process was faster
}
```

The answer comes with `reply`, like for each [question](#ask-with-data). Each repeat needs its own answer.

`Ticket.key` protects one run, not one order:

- **Lost save file:** when the run starts again, it is a new run with new keys, and it **pays again**. For "once per order" make the
  key from the order, for example `"pay ${s.order}"`.
- **Restored backup:** the run goes on from an old revision and **repeats keys**. The service then ignores a new effect. `fork` the run to
  a new thread and go on there. The fork has new keys, so effects after the backup can happen again, and open child graphs start over.
  `fork` needs a saver with `Retention.All`, also when the backup was made without it.
- **Personal data:** the key holds the name of the thread. Do not use an email address as thread.

When your code can check the other system, no person is needed:

```blood
let claim = w.claim(ticket, "pay")?
if claim is .Unsure { number, .. } {
    if find_payment(s)? { return (paid(s), .Next(.Plain)) }
    claim = w.claim_after_check(ticket, "pay", number)?
}
if claim is .Unsure { .. } { return (s, .Stop) }
pay(s)?
```

- Reply `.Wait` and not `.Pause` in such a step. With `.Pause` the run fails with `Claimed`.
- Stop other processes of the run before you allow a repeat. One of them can still do the effect.
- `open_claims(key)` lists what is in doubt. Look at it before `migrate` or `fork`.
- It costs one more save, so use it only where a repeat hurts. Use one name for each effect.

See [claim_tests.blood](../pkg/bloodgraph_runner/claim_tests.blood) and [design](design.md#claims).

## Test every crash

`crash_sweep` plays your run again and again, kills it before and after every save, kills the recovery at each of its
saves too, and checks that it always ends the same:

```blood
test "the refund happens once" {
    provide { std.sys.Clock.Fixed, bloodgraph_checkpoint.CrashTest, bloodgraph_runner.Observer.Silent } {
        assert bloodgraph_checkpoint.crash_sweep<Refund> { thread => play(thread) } == []
    }
}
```

`play` works like a new process: it resumes the run of this thread or starts it, brings it to its end, and returns the state and
the effects. When a call fails it returns `.None`. It kills only at saves, so a crash between two effects of one step is not tested.

See [sweep_tests.blood](../pkg/bloodgraph_runner/sweep_tests.blood).

## Data for all threads

The state belongs to one thread. `Store` holds what many threads share, for example what a person likes. The `Open` of
`bloodgraph_checkpoint.sqlite` and of `bloodgraph_checkpoint.file` serves it from the same place as the saves, and `Store.Memory` is
for tests. In files, `search` and `spaces` read every item, so take SQLite for many items.

```blood
let _ = Store.write<str>(["users", user], "language", "pt", .Any, ticket.key)?
if Store.get(["users", user], "language")? is .Some(item) { greet(item.read<str>()?) }
Store.update<u64>(["users", user], "visits", 0, ticket.key) { n => n + 1 }?
for item in Store.search(.{ space: ["users"], like: r#"{"kind":"food"}"#, limit: 20 })? { .. }
```

- **Once after a crash:** a step that repeats sends the same `ticket.key`, and the first write stays. When one step changes the same item
  twice, add a suffix to the key.
- **Two writers:** `update` reads again when another one was faster. By hand, pass `.At(item.revision)` and read again on `Conflict`.
- **Only the last 16 keys of an item are known.** When a very old step can come back, write one item for each step and add them up.
- A space is a path. Take the user from your own login and never from the text of a model.
- There is no search by meaning, and no item expires.

See [store_recipe_tests.blood](../pkg/bloodgraph_runner/store_recipe_tests.blood).

## Work in parallel

`fan_out(.Fixed, ..)` starts different nodes. `fan_out(.Spawned, ..)` runs one worker node many times, and the source replies
with the count: `.Next(.Spawn { branch: "", count })`. The run stops with `Status.Tasks`:

```blood
let batch = w.open<Step, Job, u64>(run)?
while true {
    let tickets = batch.next(4)?
    if tickets.len() == 0 { break }
    let results = std.tasks.par_map(tickets) { t => count(w, t, run.state().files) }
    let failures = batch.settle(results)?
    if failures.len() > 0 { fail Failed { reason: std.text.join(failures, ", ") } }
}
w.join(mut run, batch) { s, write => Job { words: s.words + write.value, ..s.clone() } }?
```

- `settle` keeps the good results and returns all errors of the workers. A failed task can run again. A result that `record`
  could not save still counts here, and the observer gets `SaveFailed`.
- Give a failed task a reason with `ticket.explain("hotel is full")` before it fails. See [Long-lived runs](#long-lived-runs).
- An ephemeral batch uses `settle_ephemeral`.
- **Different work for each item:** put the kind of work into the item, for example an enum, and let the worker `match` it.
- **A branch with many steps:** let the worker `enter` a child graph. Each branch has its own length and saves, and the join waits
  for all of them. [branch_recipe_tests.blood](../pkg/bloodgraph_runner/branch_recipe_tests.blood) has both.
- `next(4)` hands out at most four tasks at a time.
- A worker ends with `w.record(ticket, writes)`, which saves its result. `ticket.done(writes)` does not save it.
- `join` applies the writes in task order. Two writes to one field need the rule `.Reduced`.
- Each task costs one step of the limit.

## Child graphs

Inside a handler or worker, `child.enter(ticket, name, state)` starts or continues a run of another workflow. It has its own
state, limit and saves. When the child stops with `Paused(pause)`, reply `.Wait([pause])`, or return `ticket.wait([pause])` from
a worker. Then run the parent again with a handler that answers the child. For a batch call `wake` first.

- A handler can run many times before its child is done, so do no other effects in it.
- Give each child of one step its own name. A second `enter` with the same name returns the first child and ignores the new
  state, because after a restart that is how the parent finds it.
- **A child that remembers:** `enter` starts a new child for each step. `child.enter_again(ticket, name, first, update, consistent)`
  keeps one child per name for the whole life of the parent run, so it knows its earlier visits. Each step that enters it is a
  new turn, and `update` adds the input. After a crash the step continues the same turn, so nothing is added twice. Tasks of one
  parallel step need a name each, or you get `Shared`. See [memory_tests.blood](../pkg/bloodgraph_runner/memory_tests.blood).
- To use a whole graph as one node, see `as_node` in [child_tests.blood](../pkg/bloodgraph_runner/child_tests.blood).
- Children stay on disk when their step is over. `prune_children` deletes those, but not a child that remembers. Stop all processes of the thread first.

## Long-lived runs

- **List:** `bloodgraph_checkpoint.Checkpointer.threads()` names every thread with the newest save time of it and its children.
  It reads every head, so use it for a list or a cleanup, not in each step. One damaged head fails the whole list.
- **Look:** `look` returns the state, the save time and what comes next: a pause, a node, tasks, the end, or no steps left.
  It runs nothing. `refund list` and `refund clean` use both.
- **See why a step does not move:** `snapshot.tasks(key)` lists the tasks of the step. Each one is `Open`, `Saved`,
  `Waiting` with the questions of its child graphs, or `Failed` with count, time and reason of its last failed try. A child that
  runs meanwhile can already be further. A result from `ticket.done` is not saved, so that task stays `Open`.
- **Failures:** the runner counts failed tries by itself. The reason is only there when you call `ticket.explain(text)`, because
  an error text can hold private data. `Failed` is about the last try, and the next one can already run. A killed process leaves
  no failure, so do not use the count as your retry limit.
- **New turn:** `again` starts a finished run over with new input and the full step limit. It keeps the state.
- **A message that can come twice,** like a webhook: keep its ID in the state, and look for it in the run that you got from `resume`, just before `again`. The save fits only the run that you read,
  so a second worker gets `Conflict` and finds the ID after its next `resume`. Do not look with `look` first: `resume` reads again, and another worker can be faster.
  [turn_tests.blood](../pkg/bloodgraph_runner/turn_tests.blood) has the recipe.
- **New version:** a run continues in a changed graph when the change is not on its way so far. [design.md](design.md#saved-route)
  has the table. When the meaning of old nodes changes, raise a version in the codec `Identity`.
- **Migrate:** `migrate` converts a run that another version saved. `w.progress` takes the route in the new graph, or only the node
  where the run goes on. An unfinished parallel step and open
  children start again under new keys, so let children finish first.
- **History:** with `Retention.All`, `History.list` names old revisions, `recall` looks at one and `prune` drops them.
- **Fork:** `fork` starts a new run from an old revision. Its keys are new, so later effects happen again.
  `progress.origin` names the run and revision it came from. An open question keeps its text,
  so do not change what it asks about in `update`. Fork before the question instead.
- **Start at a node:** `start_at` begins a new run at a node, to skip steps or to test a part of a graph. With the state from
  `recall` you can go on from an old save at another node.
- **Go back to a step:** walk over `History.list`, `recall` each revision, stop where `next` is your node, and `fork` there.
  See `before_node` in [history_tests.blood](../pkg/bloodgraph_runner/history_tests.blood). The snapshot also has the state and the
  save time. `recall` fails on a revision with a route or a codec that does not fit this workflow.
- **Ask a question again:** fork where `next` is `Paused`, or from an older save. The newest save before the node can
  already hold the answer. A fork from there does not ask, so an old approval would count for whatever you change in `update`.
- **Long chats:** each save holds the whole state, and above `max_bytes` it fails with `PayloadTooLarge`. Let a node replace old
  messages with a summary. See `chat` in [turn_tests.blood](../pkg/bloodgraph_runner/turn_tests.blood).
- **Delete:** `bloodgraph_checkpoint.delete_thread` removes a run with its children, history and task results.

To delete old runs, compare `saved_at` with your own limit, and check with `look` that the run is `Finished`. Make sure that
nobody starts a new turn meanwhile, because `delete_thread` also deletes a run that just continued.

`saved_at` comes from the clock of the machine that saved, so it can jump. The order of saves is the revision, never the time.

Tests with full code: [turns and migration](../pkg/bloodgraph_runner/turn_tests.blood),
[history and forks](../pkg/bloodgraph_runner/history_tests.blood).

## Timeout, retry, stop

These are plain code in your app. [recipe_tests.blood](../pkg/bloodgraph_runner/recipe_tests.blood) has a tested recipe for each.

- **Retry:** use the same `Ticket.key` for every attempt, and wait longer each time. Add a random part to the wait when many
  runs call the same service.
- **Count over restarts:** save the attempt number by `Ticket.key` in your own database before each call. Then a step that kills
  its process cannot repeat forever. After the last attempt the effect can still have happened, so check or undo it by its
  key. Do not put the count into the state of the run: each save there makes a new key.
- **Lost worker:** a failed task blocks the join. After the last retry, record the failure as its result. Then the join node
  sees it and chooses the route.
- **Stop:** when the process must end, reply `.Stop` before any effect. `run` returns `Status.Stopped` and drops the state
  of that reply. All earlier steps are saved, and another process continues. In a parallel step, let the started tasks
  finish and do not ask for more.
- **Hang:** a timeout inside the process cannot end code that never waits. Run the workflow in a child process with
  `std.sys.Command.timeout_ns`, and start it again while its saves still move. After some starts without a new save, give
  up. [watchdog.blood](../apps/crash-test/watchdog.blood) does this. The limit must be longer than a start plus your slowest
  step. For a parallel step with `ticket.done` count the whole step, because nothing is saved before the join. Only the
  child is killed, not the processes that it started.

## Stream text to a screen

A handler can show its work before it returns, for example the words of a model. Send chunks through a service of your app into
a `std.sync.Channel`. [recipe_tests.blood](../pkg/bloodgraph_runner/recipe_tests.blood) has the full code.

- Chunks are only a preview. They are not saved. At the end show `run.state()`.
- Give each chunk `Ticket.key`, an attempt and its place. After a crash the key is the same and the attempt is new, so the
  screen drops the old text.
- Use `try_send`, which never waits. A slow screen then loses chunks and the run goes on.
- When the source breaks, fail the handler. Never return half a text.

Blood's `http` package can read a model's reply piece by piece. Its README calls the TLS code unaudited and not for production.

## Watch a run

Provide a layer for `Observer` to get an event for each step, or `Observer.Silent`. Each event comes with its `Source`: the key
of the run, or the ID of an ephemeral one. A child graph has its own key, so you can tell it from its parent.

Events hold names but no state. The name of a pause is one of them, so keep secrets out of it.

To show the state after each step, let the observer send a tick on `Committed`, and let the screen call `look`. A slow screen
can skip steps, but the waiting tick brings it to the newest save. The screen must also call `look` once when it starts, because
a crash can lose a tick, and repeat a `look` that failed. See `Follow` in
[recipe_tests.blood](../pkg/bloodgraph_runner/recipe_tests.blood).

For one stream with events and text in the right order, let one layer provide both services and send to one channel. See
`Combined` there.
