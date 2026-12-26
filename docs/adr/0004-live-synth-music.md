# The engine plays the music live

The music was a set of recordings from the PICO-8 version. From now on the Songs and Jingles are written as data for Nekomata's synth, which plays them while the game runs. The music can then change section on the beat, and stays editable in the engine's Song tab.

## Considered Options

- **Ship recordings**: any music program could make them, and the engine can fade them and change their volume. But they can't change section on the beat, and each change means going back to that program and exporting again.

## Consequences

- The engine can't change the volume of a playing song. A Song can't fade out or get quieter under a sound effect: it stops, or it moves to a quieter section.
- Songs share the synth's 32 voices with the sound effects, and the engine's manual promises no dropouts only up to 16.
- A Song keeps its tempo during slow motion.
- A section changes at the end of a bar, so that the music never sounds cut. The one exception is a cleared Wave: up to 2 seconds of waiting made its music feel late, so the Song breaks off on its next beat, at most half a second later at 120 bpm.
- The handles of the playing Song and Jingle are variables of `src/audio.lua`, not in `State`: a live reload kills every handle, and a variable that the reload clears tells the module to start again what `State` names.
- The sound of a Charge or a Burnout starts even right after the same one: a sound held back would leave the ship silent for as long as the state lasts.
