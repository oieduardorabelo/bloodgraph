<div align="center">

# BloodGraph

**Durable workflows that survive a crash.**

[Example](#example) · [Compared to LangGraph](#compared-to-langgraph) · [Guide](docs/guide.md) · [Design](docs/design.md) · [Roadmap](docs/roadmap.md)

</div>

> [!WARNING]
> **BloodGraph is version 0.0.1 and Blood itself is early pre-alpha.** The API will change without backward compatibility.
> Do not use it in production.

BloodGraph is a low-level workflow runtime for [Blood](https://github.com/anomalyco/blood). It takes the ideas of
[LangGraph](https://github.com/langchain-ai/langgraph) and builds them for a typed, native language: you connect plain
functions in a graph, and the runtime saves every step.

- **Durable.** With a disk saver, the next step starts only after the last one is saved. Kill the process at any moment and
  resume the run: it continues.
- **Safe retries.** Every step gets a stable key. Send it to a service that
  supports idempotency keys, and a repeat after a crash does nothing. For other services, a step can save a claim first, and
  learns after a crash that it must check.
- **Human in the loop.** A step can pause for days. The answer can come from another process, and it works only once.
- **Parallel work.** Fan out to many workers, limit how many run, and join in a fixed order. A worker whose result is
  saved does not run again after a crash.
- **Child graphs.** Each child has its own state and saves. When a child asks a question, its parent waits.
- **Time travel.** Keep all revisions, look at an old state and fork a new run from it.
- **Checked before it runs.** Missing routes, unreachable nodes, dead ends and steps without a handler are errors before the
  first step.
- **One native program.** No server and no interpreter. Save in plain files or in one SQLite file.

## Example

A refund that needs a manager from 50.00. This is the core of [examples/refund](examples/refund/main.blood):

```rust
let g = bloodgraph.StateGraph {}
g.add_node("check", "Check amount", ["small", "large"])
g.add_node("approve", "Ask a manager", ["yes", "no"])
g.add_node("pay", "Pay", [])
g.add_edge(bloodgraph.START, "check")
g.branch("check", "small", "pay")
g.branch("check", "large", "approve")
g.branch("approve", "yes", "pay")
g.branch("approve", "no", bloodgraph.END)
g.add_edge("pay", bloodgraph.END)
```

`refund graph` draws the compiled graph:

![Check amount, then ask a manager or pay](examples/refund/graph.svg)

A handler gets the state and returns the next state and where to go:

```rust
match t.tag {
    .Check => (s, .Next(.Branch(if s.cents < 5000 { "small" } else { "large" }))),
    .Approve => match s.decision {
        .Open => (s, .Pause("manager")),
        .Approved => (s, .Next(.Branch("yes"))),
        .Denied => (s, .Next(.Branch("no"))),
    },
    .Pay => {
        // A bank would get `t.key`. It is the same after a crash, so the bank can ignore a repeat.
        std.sys.Stdio.write_out("pay ${s.cents} cents, key ${t.key}\n")?
        (s, .Next(.Plain))
    }
}
```

Each command below is a new process:

```console
$ refund start r2 90000
waiting for manager
$ refund approve r2
pay 90000 cents, key ["r2","5","pay/0"]
paid
$ refund approve r2
paid
```

The second approval does not pay again. `refund list` shows the open refunds, what each one waits for and when it was saved.

## Get started

Install [Blood 0.0.19](https://github.com/anomalyco/blood#get-started), then in a clone of
this repository:

```sh
blood pkg fetch
blood run refund.main -- start r1 90000
blood run refund.main -- approve r1
```

More examples. Each folder has its `graph.svg`:

- [agent](examples/agent/) is a chat with a fake model. It streams text, asks before it sends a mail, and continues after a
  kill. No key and no network.
- [wordcount](examples/wordcount/) works in parallel. Ctrl-C stops it cleanly, and the same command continues.
- [refund](examples/refund/) also lists open refunds and deletes old ones.

The [guide](docs/guide.md) explains the rest.

Or give this prompt to your coding agent:

```text
Read AGENTS.md and examples/refund, then build me a BloodGraph workflow that ...
```

## Use it in your app

There is no release yet, so pin a commit. In your `package.blood`, with the same `rev` for all:

```blood
deps: [
    Dep { name: "bloodgraph", source: .Git { url: "https://github.com/oieduardorabelo/bloodgraph.git", rev: "COMMIT", path: "pkg/bloodgraph" }, caps: [] }
    Dep { name: "bloodgraph_checkpoint", source: .Git { url: "https://github.com/oieduardorabelo/bloodgraph.git", rev: "COMMIT", path: "pkg/bloodgraph_checkpoint" }, caps: [.Clock] }
    Dep { name: "bloodgraph_checkpoint.sqlite", source: .Git { url: "https://github.com/oieduardorabelo/bloodgraph.git", rev: "COMMIT", path: "pkg/bloodgraph_checkpoint/sqlite" }, caps: [.Clock, .Fs, .Stdio] }
    Dep { name: "bloodgraph_runner", source: .Git { url: "https://github.com/oieduardorabelo/bloodgraph.git", rev: "COMMIT", path: "pkg/bloodgraph_runner" }, caps: [.Clock] }
]
grants: [Grant { via: ["bloodgraph_checkpoint.sqlite", "bsqlite"], caps: [.Clock, .Fs, .Stdio] }]
```

Then run `blood pkg lock`.

## Compared to LangGraph

| | BloodGraph | LangGraph |
|---|---|---|
| When a step is saved | Always before the next step starts | You choose [`sync`, `async` or `exit`](https://docs.langchain.com/oss/python/langgraph/checkpointers#durability-modes). In JavaScript even `sync` [can lose recent steps](https://docs.langchain.com/oss/javascript/langgraph/checkpointers#durability-modes) in a crash. |
| Key for safe retries | Every step has one | You [create it and save it](https://docs.langchain.com/oss/python/langgraph/fault-tolerance#protect-side-effects-with-an-idempotency-key) before the effect |
| Types | Steps, state and errors are checked by the compiler. Route names are checked when the graph is built and when a step returns. | Python or JavaScript, with optional type checks |
| Program | One native file | Python or Node.js |
| Savers | Memory, files, SQLite | Memory, SQLite, Postgres and more |
| Data for all threads | `Store`, by path and value | `Store`, also by meaning |
| Token streaming | [As a recipe](docs/guide.md#stream-text-to-a-screen) | Yes |
| Model, tool and agent packages | No, [other packages do that](docs/roadmap.md#not-part-of-bloodgraph) | Yes |
| Hosting and tracing products | No | Yes, LangSmith |
| Used in production | No | Yes, by many companies |

Need Postgres or ready-made agents today? Use LangGraph.

## Why trust it?

`make -j3 verify` runs all of this offline:

- A real program is killed up to 80 times per run, on both savers. It must continue, not start
  over, and end with the same result and the same effect keys as a run without kills.
- Three real processes race on one run while some are killed. The history has the right length, and no two
  processes report the same save.
- A program that hangs is killed and started again until it finishes. A step that always hangs is given up.
- 1162 random workflows run with failing saves, crashes and two competing processes, simulated in one. An independent model says how each
  must end.
- One contract tests every saver. A new saver must pass the same checks.

A power loss is tested on a simulated disk, not on real hardware.

## Packages

| Package | Purpose |
|---|---|
| [`bloodgraph`](pkg/bloodgraph/) | Graph, checks, step limit, SVG and Mermaid. Pure, no host access. |
| [`bloodgraph_runner`](pkg/bloodgraph_runner/) | Runs handlers and saves every step |
| [`bloodgraph_checkpoint`](pkg/bloodgraph_checkpoint/) | Saver contract and memory layers |
| [`bloodgraph_checkpoint.file`](pkg/bloodgraph_checkpoint/file/) | Saves in files |
| [`bloodgraph_checkpoint.sqlite`](pkg/bloodgraph_checkpoint/sqlite/) | Saves in one SQLite file |
| [`bloodgraph_checkpoint.contract`](pkg/bloodgraph_checkpoint/contract/) | Tests that every saver must pass |

## License

[MIT](LICENSE). BloodGraph is not made by the Blood or LangChain teams.
