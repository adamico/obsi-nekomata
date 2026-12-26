# Shots come from Taps, limited by Heat

The first version of OBSI fired by itself, and a Tap only turned the ship around. Shots flew without the player doing anything. Now every Tap turns the ship and fires, which makes each press matter, and nothing fires on its own. Each Tap adds Heat, Heat fades with time, and too much of it causes a Burnout.

## Considered Options

- **Keep firing automatically**, faster when the ship is warm: rewards steady play, but shooting stays out of the player's hands and needs a second rule to learn.
- **A fixed wait between shots**: simple, but a Tap inside the wait turns the ship without firing, so the button seems to fail.

## Consequences

- A Tap adds 15 Heat out of 100. With 10, it took 16 Taps at ten a second to burn out, which felt too slow; 15 takes nine.
- A Charged Shot adds no Heat, so a Hold is the way to cool down while still attacking. It does nothing but fire: the ship carries on its way.
- A Burnout always ends with no Heat, so that the next few Taps can't cause another.
- Powerups that raise the rate of fire would only bring on a Burnout sooner. So Rapid Fire makes each Tap fire three shots, which heat as much as one.
