# Coding standards

Rules for writing and reviewing the game's code. Formatting is defined in
`.editorconfig`.

## Naming

- snake_case for functions and variables, PascalCase for modules.

## State machines

- Model an entity's modes as named states with explicit transitions, not as combinations of boolean flags.
- Change state by sending the machine (`src/fsm.lua`) an event, and put setup in its enter callbacks: timers, target speed, sounds, input locks.
- Input code detects press and release, then sends events. The player's state decides what they mean.

## Configuration and runtime state

- Keep balance numbers in `src/config.lua`, and read them from there in game logic.
- Treat config as read-only at runtime. Copy a value onto the entity before changing it.
- Resetting an entity restores every runtime field from config.
- Keep everything in `State` as plain data, never functions, so live reload keeps a run going. The one exception is the open connection in `State.online` ([ADR 0005](docs/adr/0005-online-list-apart.md)).

## Timers

- Store a timer as a countdown in seconds where 0 means expired, and let `src/timers.lua` decrement it.
- When expiry changes a state, use the timer's callback or event instead of polling the value.

## Collisions

- Within a step, move entities before checking collisions, and draw last.
- An area effect such as a shockwave records what it has hit, so that it hits each entity once.

## Comments

- The code is the what, and an ADR in `docs/adr/` is the only place for the why. Say what a value or function is with its name and LuaLS annotations (`---@param`, `---@return`, `---@class`); these are the only `--` lines in a file. Older code doesn't follow this yet.
- Annotate every module function and the shape of `State`.
