# Proposal: check before a repeat

Not built yet. When it is done, the rules move to [design.md](design.md) and this file goes away.

## The problem

A step sends money or runs a shell command. The process dies after that and before the save. The step runs again with the same
`Ticket.key`. A service that knows the key ignores the repeat. A service that ignores the key does it twice.

No library can know if the effect happened. But the step can learn that it **may** have happened, and check first.

## The idea

Save a **claim** next to the run before the effect, like `ask` saves a question. The parent run saves nothing, so its key stays.

```blood
match w.claim<Step>(t, "pay")? {
    // Nobody tried before. The claim is on disk now.
    .Mine(_) => pay(s),
    // Somebody tried and no result was saved.
    .Unsure { number, since } => match find_payment(s) {
        .Some(id) => done(s, id),
        .None => match w.ask<Step, Doubt, Verdict>(t, "pay again $number", Doubt { since })? {
            .Open(pause) => (s, .Wait([pause])),
            .Answered(.ItHappened) => done(s, "by hand"),
            .Answered(.Repeat) => match w.claim_after_check<Step>(t, "pay", number)? {
                .Mine(_) => pay(s),
                .Unsure { .. } => (s, .Stop),
            },
        },
    },
}
```

| Call | Does |
|---|---|
| `claim(t, name)` | The first call saves the claim and gets `Mine`. Every later one gets `Unsure`, also in the same process. |
| `claim_after_check(t, name, number)` | Takes the claim for one more try. The name says what you promise. Only one caller gets `Mine` for a number. |
| `release(t, name, number)` | The effect surely did not happen, for example "connection refused". The next `claim` gets `Mine`. Refused when the claim has a newer number. |
| `open_claims(key)` | Lists the claims of the current step, child graphs included. For people and tools. |

There is no call for "done". Only a confirmed save of the step is the proof, or a confirmed `record` in a worker. The claim stays
until the run moves on. So a late worker with an old ticket gets `Unsure` and never `Mine`.

## Rules inside

- **Owner:** each `claim` call has its own write ID. Two processes that claim at once can never both get `Mine`. Only a repeat of
  the same save after `CommitUnknown` uses the same ID.
- **Number:** the revision of the saver. It never goes back, also not after `release`.
- **Place:** `claim@` and the name, below the visit of the step. So a claim never meets a question or a child with the same name,
  `open_questions` does not see it, and `prune_children` deletes it with its step.
- **Delete:** `delete_thread` must delete parents before children. Then a delete that stops halfway never leaves a run without its
  claims.

## Why the number

A person answers "repeat". The step repeats, and the process dies again. Without a number the old answer would allow a third try
without a check. With it, the next doubt has a new number, so the question has a new name and nobody has answered it.

## Crash points

| Crash | Next run |
|---|---|
| Before the claim is saved | `Mine`. Nothing happened. |
| After the claim, before the effect | `Unsure`. A check too many, but safe. |
| After the effect, before the save of the step | `Unsure`. This is the case we want. |
| After the save of the step | The step does not run again. |
| The save of the claim fails | The step fails before the effect. |

## Limits

- **Two living processes.** `Unsure` can mean that another process is doing it right now, or sleeps just before it. No waiting time
  is safe. Stop the old process before you allow a repeat. `since` helps to find it.
- **`.Pause` loses the claim.** It saves the parent, so the step gets a new key and a new claim. Use `ask` with `.Wait`. The runner
  refuses `.Pause` when the step holds a claim. This catches the mistake in the code, not a race of two processes.
- **`migrate` and `fork` start without claims,** like they do for child graphs. They do not refuse, or a run in doubt could never
  move to a new version. Look at `open_claims` first and put what you found into the converted state.
- After `release`, an older question about this claim can stay open. Its answer changes nothing.
- Two effects in one step need two names. Better: one step for each.
- It costs one more save for each effect, so it is not the default.

## What changes

- New file `pkg/blood_runner/claim.blood`, one refusal in `run`, and the order in `delete_thread`. No change of the save format.
- Tests: every crash point, two processes that claim at once, "repeat" with a second crash, a late `release`, equal names of a claim
  and a question, a delete that stops halfway.
- The random workflows and the kill test get a service that ignores the key. An effect may happen twice only after an answer
  "repeat".

## Not in it

- A setting on the node. The check is different for each service, so it is code in the handler.
- A time after which a claim expires. Time cannot prove that nothing happened.
