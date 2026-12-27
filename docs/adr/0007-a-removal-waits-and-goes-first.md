# A removal waits until the server answers, and goes before any score

A player can stop posting while the server can't be reached. Their entry must still go away, even after a restart, and a score posted later must not be deleted by a removal from before it.

So `identity.waiting` in the save holds the one change that the server doesn't know yet: `letters` or `remove`. A removal is cleared only by an answer with the line `removed`, which the server gives to nothing else, and [ADR 0008](0008-only-some-refusals-keep-what-was-sent.md) says when letters are. Every connection sends a waiting removal first, and sends nothing else until it is accepted. Starting to post again doesn't call the removal off: the entry goes away, and the next score makes a new one, as it would have with a network.

Letters go after a score, because the server ignores the letters of a score that isn't the player's best.

## Considered Options

- **Calling the removal off when the player starts again**: the old entry would stay or go depending on whether the server happened to be reachable, and on whether an unanswered removal had arrived.
- **A new id for each start**: no order to keep, but the ids to remove would pile up, and a player's id would no longer be theirs for good.
- **A list of all waiting changes**: a removal makes earlier letters pointless, and only the last letters count.

## Consequences

- A lost answer means that the change is sent twice. The server accepts that.
- A removal that the server refuses holds back every score until it is accepted. The title tries again after each pause.
- Stopping also forgets the unsent score, so that starting again posts nothing from before.
- A score that got no answer can still be on its way when the player stops. If it reaches the server after the removal, over the older connection, it makes the entry again. The server can't tell it from a new score: the game would have to number its messages, and the server to keep a trace of players who left. The game opens another connection only once the older one failed or gave no answer for 15 seconds, so this is rare. Starting and stopping again removes the entry.
- The title connects by itself while a change waits. A run never does.
