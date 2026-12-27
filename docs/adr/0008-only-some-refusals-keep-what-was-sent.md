# Only a refusal for sending too often, or for the letters, keeps what was sent

The server can refuse a score, other letters or a removal, and says why in one word. The game must not ask the same thing again and again, and a player must not lose a good score for a reason that will pass.

So the reason decides:

- **`too-often`** passes by itself. The connection ends, and the unsent score, the waiting letters and the waiting removal all stay for a later connection, after the usual pause.
- **`letters`** passes once the player picks others. The unsent score stays. The game keeps the refused letters in `identity.refused` and sends nothing signed with them. The picker doesn't take them again either. The game over screen asks for others when there is a score to post, and the High scores screen says that the letters are refused.
- **Any other reason**, a block or one from a later server included, will not pass. The score or the letter change is forgotten.

An answer that isn't in the server's protocol, such as an error page, says nothing about what was sent. It counts like `too-often`: the connection ends and everything stays for a later one. So does a connection that the server closes without an answer.

A removal is never forgotten, whatever the reason ([ADR 0007](0007-a-removal-waits-and-goes-first.md)). The server only ever refuses one with `too-often`.

## Considered Options

- **Going back to the letters from before when a change is refused**: the player would post under letters they wanted to be rid of, and might not notice.
- **Forgetting the score on every refusal**: simplest, but a player who shares a busy network would lose a real record.
- **Checking letters against a list in the game**: no wait for an answer, but the list would be in two places, and an old copy of the game would have an old one.

## Consequences

- A blocked player isn't told. Their scores are dropped, one for each run.
- Only the last refused letters are known. A player who goes back to earlier ones is refused once more.
