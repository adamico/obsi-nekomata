# OBSI

A one-button space shooter. Tap to turn around and fire, hold to charge a bigger
shot, and survive endless waves and bosses.

![The ship under fire from a wave of eyes](docs/screenshot.png)

Made with [Nekomata](https://github.com/nekomata-engine/nekomata), a 2D game engine
for Lua. It began as a PICO-8 game, "One Button Santa Invaders".

## How to play

The ship moves by itself. You have one button: J, Space, left click, a tap on the
screen or gamepad A.

| Input                  | Does                                                     |
| ---------------------- | -------------------------------------------------------- |
| Tap                    | turn around and fire; too many burn the ship out         |
| Hold                   | slow down and charge; hold for too long and you burn out |
| Release a full charge  | fire a Charged Shot, which hits everything around it     |
| Arrows, WASD or d-pad  | choose the wave to start from, or see the high scores    |
| Tap a line of the menu | see the high scores without arrows                       |

- A burned-out ship can't fire for a second, but it can still be hit.
- Nine waves lead to a boss. Beat it, and a harder cycle begins.
- Hit after hit builds a combo. A miss, or two seconds without a hit, ends it and
  pays it out.
- Some enemies send your shots back, and some swallow them and spit them out.
- Powerups drift down to you: rapid fire, piercing shots, a shield and health.

## Achievements

Ten achievements wait on the title screen, under the high scores. Two of them are secret.

## Online scores

After your first run with points, the game asks whether to post your scores online. If you
agree, you pick three letters, and everyone can see them with your best score. The game also
sends the waves you started from and reached, how long the run took, and a random number that
stands for you. It sends no score if you say no.

The button under the high scores changes your letters or stops posting. Stopping removes your entry
from the online list. You can start again there too.

Without a network, the high scores show the last online list the game received, with its date.
Your best score that couldn't be sent goes out the next time the game connects.

## Run it from source

It needs Nekomata 4.2.0 or a later 4.x, which
[installs with one command](https://github.com/nekomata-engine/nekomata#readme).

```bash
nekomata run .        # play
nekomata dev .        # play with live reload (F5 resets)
./run_tests.sh        # tests, inside the engine without a window or sound
./lint.sh             # Lua linter, needs lua-language-server
nekomata export .     # desktop, web and Android builds in export/
```

`.nekomata-version` holds the oldest engine version the game runs on. Older ones
can't open the connection that the online scores need.

[docs/development.md](docs/development.md) explains the code, the sprite sheet, the
music, the sounds and the saved data. [GLOSSARY.md](GLOSSARY.md) defines the game's words.

## Credits

Design, code, art, sound and music by [kc00l](https://github.com/adamico), with help
from AI coding agents. The state machines started from an idea by
[kikito](https://github.com/kikito).

## License

- **Code:** [MIT](LICENSE)
- **Art, sound and music** (`sprites.png`, `images/`, `songs/`, `instruments/`,
  `tools/ship_cannons.png` and `docs/screenshot.png`): [CC BY-NC 4.0](LICENSE-ASSETS).
  You can share and adapt them with credit, but not sell them.
- **The Boss's voice** (`words/`): spoken by [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M),
  Apache 2.0.
- **Engine files** (`NEKOMATA_MANUAL.md`, `NEKOMATA_AGENTS.md` and `meta/`): written by
  Nekomata, and [MIT or Apache 2.0](https://github.com/nekomata-engine/nekomata#license)
  like the engine.
