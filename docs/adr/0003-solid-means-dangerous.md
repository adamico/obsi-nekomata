# What can hurt is solid, light is translucent

The game draws every color from a 32-color palette. Blending makes colors outside it, so alpha is only for light and effects: glows, trails, particles, fades and the broken pieces of what was destroyed. Ships, enemies and the core of every shot stay solid, so a player can tell at a glance what can hit them from what can't.

## Considered Options

- **Alpha anywhere**: freer, but a translucent enemy or shot looks harmless, and the pixel art loses its crisp palette.
- **No blended colors**, with fades stepping through the palette or dithered: truest to the pixel art, but glows and soft trails can't be done.

## Consequences

- A shockwave hurts, so its edge is solid and only its inside is translucent.
- The ship is translucent while it enters and leaves, when nothing can hit it.
- The engine has no additive blending, so a glow is a stack of translucent circles.
