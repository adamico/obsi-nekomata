# A save that can't be read is left alone, and a damaged one is replaced

Every part of the game shares one save, so writing a field means reading the others first. The read or the write can fail: the disk is full, or another program holds the file for a moment. Taking a failed read for an empty save would wipe the scores, the waves and the player's id, without which they can't remove their online entry. But a file that is damaged stays damaged, and the game must be able to save again.

`neko.load` raises in both cases, and only the message tells them apart. So `src/save.lua` looks for the two messages about the file's content, `load: parse:` and `valid UTF-8`. Those, and content that isn't a table with named fields, mean a damaged save, which the next write replaces. Any other error means that there may be a good save, which isn't touched.

What can't be written waits in `State.save` and goes in with the next write. When the save can't be read as the game starts, nothing is saved until the next start: the parts then began empty, and writing them would wipe their own fields.

## Considered Options

- **Taking an unknown error for damage**: the game could always save, but an error that the engine adds later could wipe a good save. The other way round, the worst is that nothing is saved.
- **Reading again later and merging**: scores can be merged, but two ids or two answers about posting can't.
- **Telling the player**: they can do little about it during a run, and the next write usually works.

## Consequences

- A failed read or write never stops the game, and shows no message.
- `tests/save_test.lua` puts damaged files where the engine reads them, so that it fails if an engine changes the two messages.
- On the web, the engine reports no failed read or write, so the game can't notice one.
