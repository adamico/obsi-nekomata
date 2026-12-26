# Domain Docs

How the engineering skills should use this repo's domain documentation.

## Before exploring, read these

- **`GLOSSARY.md`** at the repo root: the game's vocabulary.
- **`docs/adr/`**: the decisions that touch the area you're about to work in.

`/domain-modeling` (reached through `/grill-with-docs`) adds terms and ADRs as they get resolved.

## Use the glossary's vocabulary

When your output names a domain concept (an issue title, a refactor proposal, a hypothesis, a test name), use the term from `GLOSSARY.md`, not one it lists under _Avoid_. Names already in the code may differ.

If the concept isn't in the glossary, either the project doesn't use that word (reconsider) or there is a real gap (note it for `/domain-modeling`).

## Flag ADR conflicts

If your output contradicts an existing ADR, say so instead of silently overriding it:

> _Contradicts ADR-0001 (tap to shoot), but worth reopening because…_
