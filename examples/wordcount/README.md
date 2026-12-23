# wordcount

Counts the words of many files, four at a time.

![Graph](graph.svg)

```sh
blood run wordcount.main -- w1 README.md AGENTS.md docs/guide.md
```

- Ctrl-C lets the started files finish and stops. The same command continues and does not count a saved file again.
- A file that cannot be read is a result too: the other files still count, and the program names it at the end.
- A new ID starts a new count. The saves are in the folder `wordcount-runs`.
