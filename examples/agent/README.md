# agent

A chat with a fake model. No key and no network.

![Graph](graph.svg)

```sh
blood run agent.main -- ask c1 "the office is closed on Friday"
blood run agent.main -- approve c1 QUESTION   # or: deny. The first command prints it.
blood run agent.main -- show c1
blood run agent.main -- continue c1            # after a kill
```

Try it: kill the first command while the model speaks. `show` tells you where the chat is, and `continue` asks the model again.
Half an answer is never saved.

- The words on the screen are only a preview. The saved answer counts.
- The model can only ask for a mail. The `approve` node waits for you before the `send` node runs. The answer names its question,
  so an old answer cannot approve a newer mail.
- `send` passes `Ticket.key` to the mail service, so a repeat after a crash does not send twice. Here the service is the file
  `agent-mails.txt`, for one process at a time.
- For a real model, write another layer for `Model` in [model.blood](model.blood).
