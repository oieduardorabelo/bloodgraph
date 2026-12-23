# bloodgraph

Workflow graphs with named nodes, branches, loops and fan-outs. Pure Blood with `caps: []`. It decides which node runs next
and never runs one.

```blood
let g = bloodgraph.StateGraph {}
g.add_node("draft", "Draft", [])
g.add_node("review", "Review", ["good", "bad"])
g.add_edge(bloodgraph.START, "draft")
g.add_edge("draft", "review")
g.branch("review", "good", bloodgraph.END)
g.branch("review", "bad", "draft")
let app = g.compile()?
let cursor = app.transition(app.start(10), .Plain)?
```

- `compile` refuses missing or duplicate routes, unreachable nodes and nodes without an exit.
- `link` pairs each node with one of your enum tags and refuses missing or unknown handlers.
- `transition` returns a new cursor. The old one stays valid until you publish the new one.
- The step limit bounds loops.
- `svg` and `mermaid` draw the compiled graph.

Use [`bloodgraph_runner`](../bloodgraph_runner/) to run and save a graph. Design: [docs/design.md](../../docs/design.md).

## Verification

```sh
make test-graph
```
