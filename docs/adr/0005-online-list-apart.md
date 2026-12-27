# The online list is a module of its own, and its connection lives in State

The High scores screen shows the ten best scores of all players beside the five best on this machine. They come from a [leaderboard server](https://github.com/nekomata-engine/leaderboard), over a connection that can be slow, fail or drop at any moment. A run must never notice.

So `src/online.lua` does everything online, and no code of a run calls it. It connects when a screen wants the list or there is a score to send, asks, and closes the connection. `main.lua` steps it once a frame with the real time, whatever scene plays.

`State` holds plain data only, so that a live reload keeps a run going. The open connection is the one exception: it is in `State.online`.

## Considered Options

- **One module for local and online scores**: fewer files, but the local scores would depend on the network code.
- **The connection in a variable of the module**, like the handles in `src/audio.lua`: a live reload ends those handles anyway, but keeps a connection open. The variable would lose it, and the module would wait for an answer that it can't read.
- **A connection that stays open while the game runs**: the list would always be fresh, but the server would hold a connection for every player who isn't looking at it.

## Consequences

- After each connection, a good one or a failed one, the game waits `Config.ONLINE.pause_duration` before the next. An open High scores screen refreshes at that pace, and a stopped server isn't asked every frame. A score doesn't wait: it goes out at once.
- A failure shows no message. The screen keeps the last list and adds its date, or shows only the local scores when there is none.
- The best score that the server hasn't answered for is saved before it's sent. It goes out on the next connection, whatever that is for, so an open High scores screen sends it when the network is back. If the answer gets lost, the score is sent twice, which changes nothing: the server keeps each player's best. [ADR 0008](0008-only-some-refusals-keep-what-was-sent.md) says which refusals count as an answer.
