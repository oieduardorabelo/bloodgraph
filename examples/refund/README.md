# refund

A refund from 50.00 waits for a manager. Each command is a new process.

![Graph](graph.svg)

```sh
blood run refund.main -- start r1 90000
blood run refund.main -- list
blood run refund.main -- approve r1     # or: deny r1
blood run refund.main -- clean 30       # delete refunds that ended 30 days ago
```

The saves are in `refunds.db`, a SQLite file. Never use an ID again after `clean`: it would be a new refund with a new key, and
the bank would pay again. The same happens when `refunds.db` is lost. A real program makes the key of the bank from the order.
