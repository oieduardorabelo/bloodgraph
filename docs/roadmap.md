# Roadmap

## Next

- Test two real processes on one run. Today they are simulated in one process.
- Find a wrong branch name at compile time.

## Done

- Graph: branches, loops, fan-outs, joins, step limit, diagrams, saved positions
- Runner: saves, pauses, step keys, parallel tasks, child graphs, new turns, migration, history, forks, step events
- Savers: memory, files and SQLite on one contract
- Tests: kill test, simulated power loss, random workflows against a model

## Later

- Agents, model providers and token streaming
- `Store`, for data shared between threads
- `Cache`, for results of pure work

## Not planned

[Durability modes](design.md#why-there-are-no-durability-modes), a hosted runtime, a required database, a plugin registry, or compatibility with the data and API of LangGraph.
