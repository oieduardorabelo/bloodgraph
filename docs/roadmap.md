# Roadmap

**Goal:** every workflow you can build with the graph runtime of
[LangGraph](https://docs.langchain.com/oss/javascript/langgraph/overview), you can build with BloodGraph. We copy the abilities, not
the API: each one is made for Blood's types and must keep the [promises](design.md#promises) after a crash.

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
- [x] A fast read-only view of the SQLite saver, for lists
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
- [x] Effects that never repeat without a check, for services that ignore the key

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

## Memory

- [x] Short-term: the state of a thread stays over turns and restarts
- [x] Summarize old messages, so that saves stay small *(recipe)*
- [x] Start one turn for each message ID *(recipe)*
- [x] `Store`, for data shared by threads: get, put, delete, search by path and by value, list paths. In memory, in SQLite and in files.
  A step that repeats after a crash writes once.

## Tests and trust

- [x] Handlers are plain functions, and all services have fake layers for tests
- [x] `crash_sweep`: kills your own run before and after every save, in a normal test
- [x] Kill test and racing processes on a real program with questions, child graphs and failures, simulated power loss, random workflows against a model
- [ ] **L** Small examples with one topic each, from a first graph to `crash_sweep`, in the order of the LangGraph docs. The recipes
  move there from the test files.
- [ ] **S** CI on GitHub, also on Linux. Today the checks run by hand on one Mac, and on 24 December 2026 the tests, the kill runs and the races also passed once on Linux (arm64).
- [x] [bandage](https://github.com/anveld-dev/bandage) checks the package boundaries
- [x] One real agent on BloodGraph, in its own repository

## Order

`bloodgraph-agent` is a library for agents with its own roadmap. It is the first user of BloodGraph and pins an exact commit. An item
comes into the core only when a workflow without a model needs it too.

1. **What blocks an example there.** `Store` came from an agent that remembers a person in a new chat.
2. **CI,** also on Linux.
3. **Later:** a schema of the answer, idle timeout, Postgres, Redis, time travel inside child graphs.

## Not part of BloodGraph

BloodGraph runs a graph, saves each step and makes a repeat safe. These belong in other packages or in your app:

- Model providers, tools, messages and ready-made agents
- Search by meaning, because it needs a model
- A cache for results and an OpenTelemetry exporter, until an app shows that they need the core. A layer for `Observer` can already
  export events.
- A hosted platform, a visual studio, React hooks, and the data format or API of LangGraph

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
