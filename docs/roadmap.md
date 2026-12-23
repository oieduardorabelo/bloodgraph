# Roadmap

**Goal:** everything you can build with [LangGraph](https://docs.langchain.com/oss/javascript/langgraph/overview), you can build
with BloodGraph. We copy the abilities, not the API: each one is made for Blood's types and must keep the
[promises](design.md#promises) after a crash.

`[x]` is done and tested. *(recipe)* means tested example code that you copy into your app. `[ ]` is missing, with its size:
**S** is small, **M** needs a short design, **L** is a new package or a deep change. Compared with the LangGraph JavaScript docs of
December 2026.

## Graph

- [x] Nodes, edges, branches, loops, step limit
- [x] Fixed fan-out to different nodes, and one worker per item with a count known only at run time
- [x] Joins with a rule per field: one writer, or combine all
- [x] State update and route in one reply
- [x] Checks before the run: missing routes, unreachable nodes, dead ends, missing handlers
- [x] SVG and Mermaid diagrams
- [ ] **S** Branch or fan out directly from `START`
- [ ] **S** A handler can see how many steps are left, to end in a clean way before the limit
- [ ] **M** Parallel branches with several steps and different lengths. Today each parallel task is one node, and longer work
  needs a child graph.
- [ ] **M** Different kinds of workers in one fan-out, and fixed tasks together with counted ones

## Saves and threads

- [x] Every step is saved before the next one starts
- [x] Results of finished parallel tasks survive a crash
- [x] List threads, look at a run, see its open tasks, delete a thread
- [x] Savers for memory, files and SQLite on one contract
- [x] A new turn on a finished thread
- [x] `migrate` for a run of another version
- [ ] **M** Save why a task or run failed. Today a failed task looks like one that still runs.
- [ ] **M** Accept a changed graph without `migrate` when the saved route is still legal, for example after adding a node
- [ ] **S** Find threads by status, for example all that wait for a person
- [ ] **S** Remove finished child runs without deleting the thread
- [ ] **L** A saver for several machines: Postgres first, then Redis. MongoDB when somebody needs it.

## Failures

- [x] A stable key for every step, so a service can ignore a repeat
- [x] Retry with a count that survives restarts *(recipe)*
- [x] Timeout, and a recovery route after the last attempt *(recipe)*
- [x] Lost workers, graceful stop, restart of a hung process *(recipe)*
- [ ] **M** Ready-made retry, timeout and recovery for a node, with defaults for the whole graph
- [ ] **M** Idle timeout: stop a step that shows no progress

## Questions to a person

- [x] Pause for days, answer from another process, each answer works once
- [x] Change the state together with the answer
- [x] Questions from child graphs reach the parent, also several at once
- [ ] **S** Ask again after a wrong answer *(recipe)*
- [ ] **S** Breakpoints: stop before or after a chosen node *(recipe)*
- [ ] **M** A question with typed data, and a schema of the answer for a form. Today a question is only a name.
- [ ] **M** A parallel worker can ask directly. Today it needs a child graph.

## Time travel

- [x] History, look at an old state, fork from it with a changed state
- [x] A fork remembers where it came from
- [x] Find the save before a node *(recipe)*
- [ ] **S** Guide: a fork from the newest save before a node can already hold the answer, so it does not ask again
- [ ] **M** Start a run at a chosen node, to skip steps or to test a part of a graph
- [ ] **L** Go back inside a child graph and continue its parent from there

## Child graphs

- [x] Own state, limit and saves, at any depth
- [x] Two calls of one child stay apart by name
- [x] The parent routes by the result of its child
- [x] A child without saves, with `run_ephemeral`
- [ ] **S** Guide: a second child with the same name in one step returns the first one and ignores the new input
- [ ] **S** Use a graph directly as a node *(recipe)*
- [ ] **M** A child that remembers its earlier calls in the same thread

## Streaming and events

- [x] An event for each step, with the run or child it belongs to
- [x] Text and other data from inside a step *(recipe)*
- [x] The state after each step *(recipe)*
- [ ] **S** One stream with events, state and custom data together *(recipe)*
- [ ] **M** A ready-made OpenTelemetry layer for `Observer`

## Memory

- [x] Short-term: the state of a thread stays over turns and restarts
- [ ] **S** Summarize old messages, so that saves stay small *(recipe)*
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
- [x] Kill test, racing processes, simulated power loss, random workflows against a model
- [ ] **S** CI on GitHub, also on Linux. Today all checks run on one Mac.
- [ ] **M** One real app on BloodGraph

## Order

1. **Trust:** CI.
2. **Small gaps:** all recipes, guide notes and other **S** items of the core.
3. **Core:** saved errors, questions with data, questions from workers, a child that remembers, start at a node, longer and mixed
   parallel branches, compatible graph changes. Several of these change the save format, so design them together.
4. **Node policies and tracing:** retry, timeouts, recovery, the OpenTelemetry layer.
5. **`Store` and `Cache`**, with memory and SQLite.
6. **Agents:** messages, one model provider, tools, the agent loop. Then the real app.
7. **More machines and search:** Postgres, Redis, search by meaning, time travel inside child graphs.

Steps 6 and 7 can use Blood's `http`, `pg` and `redis` packages. Their TLS is unaudited and not for production yet.

## Different on purpose

| LangGraph | BloodGraph |
|---|---|
| Durability modes | Always saves first. [Why](design.md#why-there-are-no-durability-modes) |
| Edit or replay a live thread in place | `fork` into a new run. New keys keep old and new effects apart. |
| Update without a pause ID | Every answer names its question, so a late one cannot approve the next. |
| Jump to any node with `goto` | Routes are declared, so they are checked before the run. |
| Functional API and Pregel channels | One way to build a workflow: the graph. |
| Runtime context and unsaved state | Blood services and layers. |
| Input, output and private schemas | Each graph has one typed state. A child graph has its own. |
| Tasks inside a node | A step of its own, or parallel tasks with `record`. |

Not planned: a hosted platform, a visual studio, React hooks, and the data format or API of LangGraph.
