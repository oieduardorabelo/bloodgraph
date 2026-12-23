# Roadmap

**Goal:** everything you can build with [LangGraph](https://docs.langchain.com/oss/javascript/langgraph/overview), you can build
with BloodGraph. We copy the abilities, not the API: each one is made for Blood's types and must keep the
[promises](design.md#promises) after a crash.

`[x]` is done and tested. *(recipe)* means tested example code that you copy into your app. `[ ]` is missing, with its size:
**S** is small, **M** needs a short design, **L** is a new package or a deep change. Compared with the LangGraph JavaScript docs of
December 2026.

## Graph

- [x] Nodes, edges, branches, loops, step limit
- [x] Fixed fan-out to different nodes, also from `START`, and one worker per item with a count known only at run time
- [x] Joins with a rule per field: one writer, or combine all
- [x] State update and route in one reply
- [x] A handler sees how many steps are left
- [x] Checks before the run: missing routes, unreachable nodes, dead ends, missing handlers
- [x] SVG and Mermaid diagrams
- [x] Parallel branches with several steps and different lengths, each as a child graph *(recipe)*
- [x] Different kinds of work in one fan-out, chosen by the item *(recipe)*. The diagram shows one worker node.

## Saves and threads

- [x] Every step is saved before the next one starts
- [x] Results of finished parallel tasks survive a crash
- [x] List threads, look at a run, see its open tasks, delete a thread
- [x] Savers for memory, files and SQLite on one contract
- [x] Find the runs that wait for a person, and their questions
- [x] Delete child runs of finished steps
- [x] A new turn on a finished thread
- [x] A run continues when the graph changes ahead of it, and `migrate` for all other changes
- [x] Failed tries of a task: count, time, and a reason when the app gives one
- [ ] **L** A saver for several machines: Postgres first, then Redis. MongoDB when somebody needs it.

## Failures

- [x] A stable key for every step, so a service can ignore a repeat
- [x] Retry with a count that survives restarts *(recipe)*
- [x] Timeout, and a recovery route after the last attempt *(recipe)*
- [x] Lost workers, graceful stop, restart of a hung process *(recipe)*
- [ ] **M** Ready-made retry, timeout and recovery for a node, with defaults for the whole graph
- [ ] **M** Idle timeout: stop a step that shows no progress
- [ ] **M** A node that never repeats without a check, for services that ignore the key. Its start is saved. When it comes back
  after a crash without a result, it checks the other system or asks a person.

## Questions to a person

- [x] Pause for days, answer from another process, each answer works once
- [x] Change the state together with the answer
- [x] Questions from child graphs reach the parent, also several at once
- [x] Ask again after a wrong answer *(recipe)*
- [x] Breakpoints: stop before or after a chosen node *(recipe)*
- [x] Questions and answers with your own types, from any node or worker
- [ ] **M** A schema of the answer, so that a UI can draw a form

## Time travel

- [x] History, look at an old state, fork from it with a changed state
- [x] A fork remembers where it came from
- [x] Find the save before a node *(recipe)*
- [x] Start a run at a chosen node, to skip steps or to test a part of a graph
- [ ] **L** Go back inside a child graph and continue its parent from there

## Child graphs

- [x] Own state, limit and saves, at any depth
- [x] Two calls of one child stay apart by name
- [x] The parent routes by the result of its child
- [x] A child without saves, with `run_ephemeral`
- [x] Use a graph directly as a node *(recipe)*
- [x] A child that remembers its earlier calls in the same thread

## Streaming and events

- [x] An event for each step, with the run or child it belongs to
- [x] Text and other data from inside a step *(recipe)*
- [x] The state after each step *(recipe)*
- [x] One stream with events, state and custom data together *(recipe)*
- [ ] **M** A ready-made OpenTelemetry layer for `Observer`

## Memory

- [x] Short-term: the state of a thread stays over turns and restarts
- [x] Summarize old messages, so that saves stay small *(recipe)*
- [ ] **L** `Store`, for data shared by threads: get, put, delete, search by namespace, list namespaces, filter by value.
  Memory and SQLite first.
- [ ] **L** Search by meaning in `Store`. Needs a model provider.

## Cache

- [ ] **M** `Cache`, for results of pure work, with a key and a time to live. Memory and SQLite first.

## Agents

Only [examples/agent](../examples/agent/) exists, with a fake model.

- [ ] **L** Model providers, with streamed tokens and typed output
- [ ] **L** Tools: typed input, errors that go back to the model, progress events, questions before a dangerous call
- [ ] **M** Messages: add, replace, remove, trim, count tokens
- [ ] **M** A ready-made agent loop from the parts above
- [ ] **S** Examples: prompt chain, router, orchestrator with workers, evaluator loop, search in documents

## Tests and trust

- [x] Handlers are plain functions, and all services have fake layers for tests
- [x] Kill test and racing processes on a real program with questions, child graphs and failures, simulated power loss, random workflows against a model
- [ ] **S** CI on GitHub, also on Linux. Today all checks run on one Mac.
- [ ] **M** One real app on BloodGraph

## Order

1. **Check before a repeat:** the node for services that ignore the key. [Proposal](repeat-proposal.md)
2. **One real agent**, as an app: a real model through [openrouter-blood-sdk](https://github.com/oieduardorabelo/openrouter-blood-sdk),
   streamed text, two or three tools, and a question before a dangerous one. The tests keep a fake model.
3. **Packages from what worked there:** messages, tools, the agent loop.
4. **What the agent missed most.** Probably `Store` and ready-made retry.
5. **Later:** OpenTelemetry, `Cache`, a schema of the answer, Postgres, Redis, search by meaning, time travel inside child graphs.
6. **CI.**

A real app comes before more core features, so that needs choose them and not a comparison.

## Different on purpose

| LangGraph | BloodGraph |
|---|---|
| Durability modes | Always saves first. [Why](design.md#why-there-are-no-durability-modes) |
| Edit or replay a live thread in place | `fork` into a new run. New keys keep old and new effects apart. |
| Update without a pause ID | Every answer names its question, so a late one cannot approve the next. |
| Jump to any node with `goto` | Routes are declared, so they are checked before the run. |
| Conditional edge from `START` | The first node decides. Its choice is saved like any other step. |
| Functional API and Pregel channels | One way to build a workflow: the graph. |
| Runtime context and unsaved state | Blood services and layers. |
| Input, output and private schemas | Each graph has one typed state. A child graph has its own. |
| Tasks inside a node | A step of its own, or parallel tasks with `record`. |

Not planned: a hosted platform, a visual studio, React hooks, and the data format or API of LangGraph.
