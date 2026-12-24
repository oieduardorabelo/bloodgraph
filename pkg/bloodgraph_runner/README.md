# bloodgraph_runner

Runs the handlers of a [`bloodgraph`](../bloodgraph/) and saves every step with a
[`bloodgraph_checkpoint`](../bloodgraph_checkpoint/) saver. It needs only `.Clock`, for the savers in memory.

| Need | Call |
|---|---|
| Start, continue | `Workflow.start`, `Workflow.resume`, then `Workflow.run` |
| Wait for a person | reply `.Pause(name)`, later `Run.answer` |
| Parallel tasks | `Workflow.open`, `Batch.next`, `Workflow.record`, `Batch.settle`, `Workflow.join` |
| An effect that must not repeat before a person says so | `Workflow.claim_or_ask` |
| The same, when your code can check | `Workflow.claim`, `Workflow.claim_after_check`, `open_claims` |
| Stop before a step, continue later | reply `.Stop` |
| Child graph | `Workflow.enter`. When it asks, reply `.Wait(pauses)` or return `Ticket.wait`. |
| Child graph that remembers earlier visits | `Workflow.enter_again` |
| Next turn of a finished run | `Workflow.again` |
| See where a run is, without running it | `Workflow.look` |
| See which tasks are saved and which wait or failed | `Snapshot.tasks` |
| Say why a task fails | `Ticket.explain` |
| Old states and forks | `Workflow.recall`, `Workflow.fork` |
| Move a run to a new version | `Workflow.migrate` |
| No saves | `Workflow.start_ephemeral`, `Workflow.run_ephemeral`, `Batch.settle_ephemeral` |
| Watch steps | a layer for `Observer`, or `Observer.Silent` |

After a crash between an effect and its save, a handler runs again with the same `Ticket.key`. Send this key to external
services. It starts with the `id` of `start`, so give each run a new one, for example 16 random bytes.

A complete program: [examples/refund](../../examples/refund/main.blood). Timeout, retry, lost worker and graceful stop:
[recipe_tests.blood](recipe_tests.blood). More: [guide](../../docs/guide.md) and [design](../../docs/design.md).

## Verification

```sh
blood test pkg/bloodgraph_runner
make -j3 verify
```
