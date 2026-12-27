# Posting is asked once, on the game over screen, and nothing is marked

The game may only post a score once the player agrees, and it asks once. The moment to ask is right after a run, when there is a score to post. But then many players are still hitting the button, and it is the only button.

So the question takes no input until the button has been quiet for a moment, and no answer is marked at first: the button does nothing until an arrow marks one. A tap counts only on an answer.

The player is a random id of 32 hexadecimal digits, made when they agree. It works as a password for their entry, so it comes from the system's random device where there is one. Lua's own random numbers follow from the time, and two web players could get the same.

## Considered Options

- **"No" marked at first**: safe for privacy, but a player who mashes the button is never asked again and doesn't know why.
- **Asking on the title screen**: nobody mashes there, but a new player has no score yet and only wants to start.
- **A screen of its own before game over**: it would hold back the score and the new record Jingle.

## Consequences

- A phone has no arrows. The answers, the letters, the title's menu and the way back to the title each have an area to tap.
- Where there is no random device, as on Windows, the id mixes Lua's random numbers with the exact time of the answer.
