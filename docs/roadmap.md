# Roadmap

## Done

- Graph: branches, loops, fan-outs, joins, step limit, diagrams, saved positions
- Runner: saves, pauses, step keys, parallel tasks, child graphs, new turns, migration, history, forks, step events, a read-only look at a run and its tasks
- Savers: memory, files and SQLite on one contract, with a list of all threads and the time of each save
- Recipes: timeout, retry over restarts, lost workers, graceful stop, watchdog, text streaming, a live view of the state
- Tests: kill test, a watchdog over hung processes, real processes racing on one run, simulated power loss, random workflows against a model

## Later

- Agents and model providers
- `Store`, for data shared between threads
- `Cache`, for results of pure work

## Not planned

[Durability modes](design.md#why-there-are-no-durability-modes), a hosted runtime, a required database, a plugin registry, or compatibility with the data and API of LangGraph.
