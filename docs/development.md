# Development

How the code, the art, the music, the sounds and the saves are laid out. Read it before changing them.

## Layout

- `main.lua`: config and scene switching
- `src/clock.lua`: how many fixed 60 Hz steps each rendered frame runs. What moves is
  drawn between its last two places: draw it at `View.position(thing)`, not at its x and y
  ([ADR 0010](adr/0010-fixed-steps-counted-in-seconds.md))
- `src/config.lua`: screen, field and all balance numbers, in field pixels and seconds
- `src/game.lua`: a Run, a Tutorial or a Demo, as `game.kind` says. All three have the same step,
  `Game.step`, which takes the button's samples from its caller. `Game.draw_field` and
  `Game.draw_panels` are apart, for a scene without side panels. A game has to be in `State.game`
  while it is stepped or drawn. `game.state` is that of the wave machine
- `src/run.lua`: what only a Run leaves behind or shows: its place in the High Scores, an unlocked
  Wave, and a current score that counts as the best one
- `src/player.lua`, `enemy.lua`, `bullet.lua`, `powerup.lua`: the things on screen
  Active powerups end with the Wave. When a Treasure's death ends the Wave, `Powerup.deliver` flies
  its drop to the ship for the next one, while all other drops are lost. It has to arrive before
  the ship is gone
- `src/difficulty.lua`: how often and how fast enemies attack in each wave
- `src/ship_shape.lua`: the ship's shape for its powerups, and the morphs between
  shapes
- `src/combat.lua`: every hit, kill and shockwave
- `src/slow_motion.lua`: slows time on big moments. Whatever moves or counts down
  multiplies by `game.time_scale`; clocks and the background don't. Neither do the field's
  shake and the white flash before a break-up, so that they stay short.
  The ship's destruction replaces whatever slow motion is running with its own
- `src/waves.lua`, `wave_fsm.lua`: the wave DSL, and progression between waves. The last hit
  leads to `ship_destroyed`: what is on the field moves on in slow motion but nothing hits,
  attacks or scores, then the game over screen follows. The score is saved as it starts, and
  the music stops so that `ship_explosion` sounds alone. `game.rank` tells the game over screen
  about a new best score. Once the destruction has played to its end, the
  machine stays in `over`, and only the game play scene of a Run goes on to the game over screen.
  `WaveFsm.leave_out_waves` makes a new game one in which no Wave begins, and
  `WaveFsm.hold_waves_open` keeps a Wave going when no Enemy is left
- `src/achievement_rules.lua`: watches a game for what the Achievements ask for, in `game.deeds`, which starts over
  with each Wave. The modules in which something happens tell it so. Only a Run unlocks or counts anything
- `src/achievements.lua`: what is unlocked and counted, its save, and the notices in the left panel. The list
  and its numbers are `Config.ACHIEVEMENTS` and `Config.ACHIEVEMENT_RULES`. An id is for good once released: it is
  in the saves of the players. A name has to fit two lines of 12 letters
- `src/libraries/achievements.lua`: an unchanged copy of Nekomata's community library. Replace the file to
  update it
- `src/score.lua`, `leaderboard.lua`: points and combos, and what is saved
- `src/online.lua`: the online top 10. The only module that opens a connection. A screen that
  shows the list calls `Online.want_list` in every step. `Online.post` sends a score at once.
  Both only note a message in `online.wanted`: each connection sends what is wanted, one message
  at a time, in the order of `REQUEST_ORDER`. What the server doesn't know yet, the change in
  `State.identity.waiting` and the unsent score, goes out on every connection until the server takes
  it or refuses it for good ([ADR 0007](adr/0007-a-removal-waits-and-goes-first.md),
  [ADR 0008](adr/0008-only-some-refusals-keep-what-was-sent.md))
- `src/offline.lua`: what `src/online.lua` saves for when there is no network: the last list with
  its date, and the unsent score
- `src/identity.lua`: who the player is online: the answer about posting, the letters and whether the
  server refused them, the id, and the change that waits for the server
- `src/posting_panel.lua`: what the button on the High scores screen opens, in place of the scores:
  other letters, stop posting or start again
- `src/question.lua`, `letter_picker.lua`: a yes or no question and the three letters, for any
  screen with a free lower half. The screen keeps their state and asks `update` for the answer
- `src/save.lua`: the only module that reads or writes the save. A failure never stops the game
  ([ADR 0009](adr/0009-an-unreadable-save-is-left-alone.md))
- `src/fsm.lua`: state machines from a string DSL
- `src/view.lua`: drawing; only it knows where the field sits on the screen. Its shapes,
  sprites and texts take an optional alpha. `View.glow` draws every glow. Draw glows before
  what they could cover, so that ships, Enemies and shots stay solid: `Bullet.draw_light` comes
  long before `Bullet.draw`. There are two exceptions: the glow on the Boss's core goes over its
  sprite, and that of a powerup over the ship
- `src/audio.lua`: the only module that calls the engine's sound functions. It keeps the names of
  the Song and Jingle that play in `State`, and starts them again after a live reload.
  `Audio.cut_to_title` leaves out everything but the title Song until `Audio.restore`, also after a
  live reload. No other module needs to check for it, and `Audio.play_jingle` still returns the length
- `src/random.lua`: random numbers around zero
- `src/vfx.lua`: particles, smoke, bursts of light, hit texts and the shake, which moves the field only.
  Don't use `effect.screen_shake`: it moves the panels too
- `src/breakup.lua`: breaks any sprite into pieces, by a kind in `Config.BREAKUPS`. The pieces
  are in `game.pieces`, and the white sprites that come before them in `game.flashes`
- `src/boss_damage.lua`: the glow on the Boss's core, and the smoke and shudder that show its
  damage, by the stages in `Config.BOSS_STAGES`. The shudder moves the drawing only
- `src/wreck.lua`: the beaten Boss, in `game.wreck` until its final burst. It's no longer an
  Enemy, and the wave machine waits in `boss_exploding` until the burst calls
  `WaveFsm.end_explosion`
- `src/input.lua`: what went down since the last step. `pressed.button` is the one button, a tap
  included, and `pressed.tap` the place of a tap or click. A phone has no arrows, so whatever
  they do in a menu needs an area to tap too (`Input.tapped`). `by_touch` says whether the last input
  came from a finger, and starts true on Android: a text that names a key needs another one for touch
  (`Input.hint`)
- `src/hud.lua`: the side panels and the wave messages
- `src/sprites.lua`: where each sprite is on `sprites.png`
- `src/stars.lua`: the sky, which every scene steps and draws over the whole screen. Star
  positions follow from the distance in `State.sky`, so it carries on between scenes.
  Entering a scene or a state of the wave machine sets its speed (`Stars.rush`,
  `Stars.calm`) and the Cycle's color (`Stars.show_cycle`), which the field's border shares
- `src/attract.lua`: the loop of the Attract Mode, and its data in `State.attract`. The title calls
  `Attract.wait` in every step, which counts down to the start. Each round shows one act, a scene in
  `Attract.ACTS`, then the High Scores. The acts take turns in the order of `TURNS`, and a turn without
  an act is skipped. The loop itself handles presses, calms the sky and cuts the sound to the title Song
  from its start until the title comes back, so an act only plays and says when it is over.
  A press starts the turns again, but not what an act keeps for itself in a field of its own in
  `State.attract`. The durations are in `Config.ATTRACT`
- `src/secret_code.lua`: recognizes the Secret Code among what is pressed on the title. It compares the latest
  presses with each code in `Config.SECRET_CODES`, so that a wrong one needs no case of its own. The title asks it
  before its menu, and forgets what was pressed when the posting panel opens
- `src/scenes/`: title, game play, game over, `achievements`, which lists them, and `attract`, which draws the loop
- `src/scenes/boss_message.lua`: the Boss Message: static, the voice with its phrase, then the whole phrase, as
  `Config.BOSS_MESSAGE` says. The words and the glow follow the scene's own clock, so they also work without
  sound. After a change to the voice, set `voice_duration`, `breath` and the time of each word again
- `src/scenes/tutorial.lua`: the act that shows a Tap, a Charged Release and a Burnout. It plays
  `Config.TUTORIAL`: steps with a caption, evenly spaced presses and targets. The ship and the drawn
  button get the same presses. The game leaves out its Waves, so the targets, which are real Enemies,
  wait forever. A live reload can change the steps, their number too, while it plays. Their `drop_chance` is 0. The ship's places follow
  from the presses, so after a change to them or to the balance, run its tests and look at it again:
  each target should be in the way of a shot
- `src/scenes/demo.lua`: the act that shows a fight. It sets the fight up from `Config.DEMO`, steps it with
  the bot's button and says when it is over. The fights take turns, and a press doesn't start their order
  again: what it keeps from one Demo to the next is in `State.attract.demo`. The Boss's Wave is held open
  here, so the game stays in `combat` until the Boss's last pieces are gone and "Boss defeated!" never shows
- `src/bot.lua`: presses the button in the Demo, in any Wave. `Bot.is_button_down` looks at the game and
  answers for one step; it changes nothing but its own memory, a `Bot`, which is new for each Demo. It
  acts on what was on the field `Config.BOT.reaction_time` ago: it predicts where the ship will be if it
  carries on, turns or holds, and where the shots and Divers will be. The rules for that which are the
  game's own come from `Player.acceleration`, `Player.bounce` and `Enemy.TURN_BACK_Y`. After a change to its numbers or to
  the balance, play many Demos of each fight with different seeds, and count the hits and the lost ships
- `tools/bake_sheets.py`: regenerates the recolored sheets from `sprites.png`
- `tools/build_sound_test.py`, `tools/.sound_test/`: the sound test page
- `tests/helper.lua`: steps the game, and `record_draws` lists what a scene draws. A
  `gfx` function that no scene used before needs a line in its `DRAWING`
- `tests/whole_game.lua`: plays the real `main.lua` with every scene, for tests of what leads from one
  scene to the next. Start it inside `ScriptedNetwork.with`, so that nothing connects
- `tests/demo_scene.lua`: starts the whole game with the Demo about to play, for any of its fights
- `tests/scripted_network.lua`: stands in for `net.connect`, so that a test plays the server. It also
  steps a scene with its connection, and taps on texts, which have no width in the tests
- `tests.lua`: runs one suite a frame, because `nekomata check` stops any callback that
  takes 10 seconds. Keep each suite under 4 seconds

Everything mutable lives in the global `State`, as plain data, so live reload
keeps a run going. State names and timers are stored; functions are not. The one
exception is the open connection in `State.online` ([ADR 0005](adr/0005-online-list-apart.md)).
Compound assignment (`x += 1`) only works on a line of its own.

## Screen and field

The screen is 480x244. The 320x240 field sits in the middle, with an 80 px panel
on each side and 2 px above and below, just enough for the field's border: on a phone
held sideways, the height decides how big everything is. The left panel shows score, best score,
wave, cycle and time, the right one health, active powerups and combo. Only game
objects, hit texts and wave messages go over the field. Game code uses field coordinates: (0, 0)
is the field's top left pixel and (319, 239) its bottom right one. The panels are
at negative x and from x = 320 on. An entity's x and y are the centre of its
hitbox, and `size` is the hitbox's radius.

## Art

`sprites.png` is 192x192. Each sprite has a fixed place, so it can be redrawn
without changing code. After any change, run `python3 tools/bake_sheets.py`
(needs Pillow) to refresh the copies in `images/` used for flashes and the ship's
cannons.

| Sprite                          | Name         | Top left (x, y) | Size  | Room for           |
| ------------------------------- | ------------ | --------------- | ----- | ------------------ |
| Ship                            | `ship`       | 0, 0            | 15x24 | 4 rows of 6 frames |
| Shooter                         | `p`          | 96, 0           | 16x16 | 6 frames           |
| Diver                           | `k`          | 96, 16          | 16x16 | 6 frames           |
| Reflector                       | `r`          | 96, 32          | 16x16 | 6 frames           |
| Absorber                        | `a`          | 96, 48          | 16x16 | 6 frames           |
| Treasure                        | `treasure`   | 96, 64          | 16x16 | 6 frames           |
| Rapid fire powerup              | `rapid_fire` | 96, 80          | 16x16 | 1 frame            |
| Piercing powerup                | `piercing`   | 112, 80         | 16x16 | 1 frame            |
| Shield powerup                  | `shield`     | 128, 80         | 16x16 | 1 frame            |
| Health powerup                  | `health`     | 144, 80         | 16x16 | 1 frame            |
| Window icon                     | `icon`       | 160, 80         | 16x16 | 1 frame            |
| Medal of an Achievement         | `medal`      | 176, 80         | 16x16 | 1 frame            |
| Elite Shooter                   | `P`          | 0, 96           | 20x20 | 6 frames           |
| Elite Diver                     | `K`          | 0, 116          | 20x20 | 6 frames           |
| Elite Reflector                 | `R`          | 0, 136          | 20x20 | 6 frames           |
| Elite Absorber                  | `A`          | 0, 156          | 20x20 | 6 frames           |
| Boss                            | `B`          | 128, 96         | 64x64 | 1 frame            |
| Shots (reserved, not drawn yet) |              | 0, 176          | 16x16 | 6 frames           |

- Frames run left to right with no gap, except the ship's: its cells are 15 px
  wide but start every 16 px.
- The middle of a sprite is drawn on the centre of its hitbox. The ship's hitbox
  is centred on pixel (7, 16) of its cell instead, counting from 0.
- Ship rows are its shapes: normal, piercing, rapid fire, both. The frames of a
  row are moving, charging, three frames that are not used, and the morph into that
  shape (empty for normal). The ship shows the row of its active powerups. A charging ship shows its new
  shape at once, since morphs have no charging frames.
- Shots and the charge effect start at the top pixel of the ship's frame. When a
  redrawn frame is taller or shorter, change `SHIP_TIPS` in `src/sprites.lua`.
- The ship leans by shifting the rows above its hitbox's centre, and recoils by moving
  the whole picture and its flame. Neither moves its x and y, where shots start or the
  hitbox. The flame starts `Config.FLAME.root_y` pixels under the hitbox's centre, so
  every ship frame needs a solid middle column down to there.
- The ship's cannons are drawn dark gray while a tap wouldn't fire, as in a burnout. Their
  pixels are marked in `tools/ship_cannons.png`, laid out like the ship's part of
  the sheet. Update it when redrawing the ship.
- The ship is translucent while it enters or leaves, in its usual colors and shape, and
  isn't drawn while it waits. Nothing hits it or its shield then. `Config.ARRIVAL` sets
  the lights that close in on it.
- The Boss, powerups and icon have one frame. Every other enemy has six, in this
  order: open, looking right, looking left, closed, opening, half open. It shows
  4 while flying in, then 5, 6, 1 on arrival, then 1, 2, 1, 3 over and over. The
  stand-in shapes repeat one picture six times, so animated art can replace them.
- The hit flash and attack warning fill a sprite's opaque pixels with one color.
- The Shooter has its final art. The other enemies are stand-ins: a shape for each
  kind, and mauve for every elite.
- Shots, the shield and effects are drawn as circles and dots by the code.
- Powerups and the Treasure bob in the drawing only: their hitbox stays in place.

`palette.png` holds Picotron's 32 colors (system 0.2.0h and later) in order, so
Picotron color `n` is palette slot `n + 1`. The first 16 are PICO-8's and keep
their `gfx.COLOR_*` names. The values come from
[Lospec](https://lospec.com/palette-list/picotron-020-wip-v6) and agree with
[shrinko8](https://github.com/thisismypassport/shrinko8/blob/main/picotron_defs.py).

## Songs

A Song is a file in `songs/` that the Song tab of `nekomata tools` opens. Its instruments
are in `instruments/`, with names that start with `song_`, and only Songs and Jingles use them.
The engine's synth makes every sound: the game has no recordings but
the one word file of the Boss Message.

To add a Song, save its file in `songs/` and start it with `Audio.play_song(name, section)`. A
combat Song goes in `COMBAT_SONGS` in `src/waves.lua` instead.

- `src/waves.lua` names the combat Song of each cycle and the section of each wave;
  `src/audio.lua` finds a section by its name.
- A section starts at a Song's first row, at each `loop_start` and after each `loop_back`
  or `stop`. Its name is the first chain of that row. The Song tab opens a file with any
  extra field, such as `sections`, read-only.
- A combat Song has the sections `quiet`, `waves_1`, `waves_4` and `waves_7`. Each row is
  one bar long, because a Song changes section when a row ends. Its second track, the kick, has
  four steps a beat in every row: `Audio.play_on_beat` reads the beat there.
- Each fight goes on with the phrase of its section after the one in which the last Wave was
  cleared, and after the last phrase with the first. So phrases are 8 rows long and count from the
  section's first row. A new run or another Song starts at the top.
- The Boss Song has the sections `steady` and `frantic`, with the same riff, bass and chords. It
  moves to `frantic` at half the Boss's health (`Audio.move_song`). Its rows are one bar long too.
  `song_riff` plays the riff.
- When a Wave is cleared, the Song starts again in `quiet` on its next beat, together with the
  wave clear Jingle. `song.play` does nothing to a Song that plays, and a stopped handle is dead,
  so the module stops the Song and compiles it again.
- A Song and the Jingle over it use at most 10 voices, also at the moment they start, when the
  notes of the louder section still fade. A note whose envelope is longer than the time to the
  next one takes a second voice. Above 120 bpm that includes `song_bass`: use
  `song_bass_short`, and leave a step between notes of the kick, the snare and the open hat.
- The title and game over Songs have the sections `intro`, which plays once, and `loop`. They
  start in `intro`, and the Song's own markers do the rest.
- `song_arp_echo`, the title's arpeggio, relies on the title's 100 bpm: the engine's echo of
  300 ms is an eighth note there.

A Jingle is a file in `songs/` like a Song's, without loops: it plays once. To add one, save its
file and start it with one of the two functions below.

- `Audio.play_jingle` plays one in place of all other music, and `Audio.play_on_beat` over the
  Song. Over a Song it takes the Song's `bpm`, so one file fits every combat Song. The wave
  clear Jingle plays over the first bar of `quiet`, in F minor.
- `Audio.play_jingle` can name a Song and a section to play after the Jingle. The new record
  Jingle, as long as the game over Song's `intro` and in its tempo, leads into `loop` that way.
- `Audio.play_jingle` returns the Jingle's length, for a timer that waits for its end. The length
  comes from the file, because a song's clock stands still where there is no sound. Don't use `TPO`
  or `HOP` steps in a Jingle: the count doesn't know them.
- A Jingle without a Song lasts less than the time until what follows it: 2 seconds for get
  ready and wave clear (`Config.TRANSITION_DURATION`), and 0.88 seconds for the Boss warning, from
  the Boss's arrival to the start of the fight. Only victory can have any length: the next Cycle
  starts at its end.
- `song_fanfare` is the lead for Jingles, 10 dB louder than `song_lead`.

## Sound effects

A sound effect is a file in `instruments/`, played by its name with `Audio.play`. To add
one, save its file there and call `Audio.play(name, x)` where the moment happens, with the x of
what makes the sound, or none for a sound of the menus or the whole field. The sound of an Enemy's
death is its `death_sound` in `Config.ENEMIES`, and of an Absorber that takes one shot too many its
`burst_sound`.

- `Audio.play(name, x, step)` pitches a sound by its scale in `Config.SOUND.scales`. Combo hits
  climb F natural minor, the scale of the Songs, and stay on its last step.
- The same sound starts at most once every 50 ms. Two sounds that a full Formation makes all the
  time have longer limits in `Config.SOUND.repeat_delays`: 100 ms for `enemy_shot` and 150 ms for
  `attack_warning`. `dive` has the usual limit, so that Divers on both sides are heard. When a Combo gets several hits within that time, the first one
  sounds, and the next to be heard has the pitch of the whole count.

### Levels

Andrea set the balance by ear. `Config.SOUND_GROUPS` holds it: each group has a level in dB, added to the
volumes in the files of its sounds, Songs or Jingles. `Audio` applies it when they start.

- To make a kind of sound louder or softer, change the level of its group. To even out one sound with
  the rest of its group, change the `volume` in its file, or its trim for a Song or a Jingle.
- A new file needs a group: `tests/sound_level_test.lua` fails without one.
- The instrument editor and the Song tab play a file without its group's level.

These are the levels in the game, each alone: the loudest 400 ms in LUFS, which weighs a sound as ears hear it.

| Sounds | LUFS |
| --- | --- |
| Boss explosion, ship explosion | -10, -12 |
| Hits on the ship and its shield | -14 |
| Cues of high Heat and of a powerup that ends | -16 |
| Jingles | -16 |
| Charged Shot | -17 |
| Rewards | -16 to -22 |
| Charge and Burnout | -20 to -21 |
| Title Song, Boss Song | -21, -23 |
| Combat Songs with all their layers | -23 |
| Kills | -20 to -24 |
| The player's shots and what they hit | -23 to -27 |
| Menus | -24 to -28 |
| Combo hits | -30 |
| Attack Warnings and dives | -30 |
| Enemy shots | -35 |

The Boss Message has the only voice. `instruments/boss_voice.lua` speaks `words/all_your_base.lua`, a recording
that `nekomata word` encoded. Its last four frames are silent: a word that ends on a sound never stops. More
than about 100 ms of silence inside a word can end it early, so the pause is a breath.

## Sound test page

`python3 tools/build_sound_test.py` writes `export/sound_test.html`, a page with a button
for each sound in `instruments/` and each section of the Songs and Jingles in `songs/`.
It opens from disk in a browser. Build it again after changing a sound: it finds new files by
itself. The first build downloads the engine's web template.

- The page's code is in a hidden folder because `nekomata export` bundles every other
  `.lua` file in the repository.
- A sound with a scale goes up a step with each press, until "stop".
- The instruments that start with `song_` have no button: a Song's sections play them.

## Online scores

The title's High scores screen gets its online list from a
[leaderboard server](https://github.com/nekomata-engine/leaderboard), whose README describes the
messages. The address is `Config.ONLINE.server`. To
try changes without touching the real list, follow that README to start the server on your own
machine and fill it with made-up scores, set the address to `ws://localhost:8787` and run the
game. Without the server, the screen shows the last list it received with its
date, or only the local scores.

After the first run with points, the game over screen asks whether to post scores, then for
three letters. From then on every run with points is posted, and the server keeps the best one.
When the server refuses the letters, the game over screen asks for others and sends the score with
them. If the player has left, the next game over with points asks, and the button under the high
scores says so and lets them pick others. A score refused because the player sends too often goes out
later, and so does one that got an answer the game can't read. One refused for any other reason is dropped.
To be asked again, remove `identity` from the save.

The button under the high scores changes the letters, or stops and starts posting. Stopping removes
the player's entry and forgets the unsent score. Without the server, or when it says that the player
sends too often, the change is saved and the title tries again after each pause, also after a restart.

`Config.RULES_VERSION` tells the server which scores to list. Before raising it, raise `rules`
in the server's `src/games.js`: the server refuses a version that it doesn't know.

## Saved data

Each part of the game keeps its own fields in the save and writes them with `Save.write`,
which leaves the others alone. A damaged save counts as empty and is replaced. One that can't be
read for another reason is left alone.

`src/identity.lua` keeps the field `identity`. An answer or letters that can't be right are
asked for again.

`src/offline.lua` keeps two fields, each with the rules version it was made under: `online_list`,
and `unsent_run`, which is empty when no score waits for the server. Under another
rules version, or with values that can't be right, they count as missing.

`src/leaderboard.lua` keeps the five best scores and the furthest wave reached,
with a `version`. When a rule change makes old scores unfair, raise
`Config.RULES_VERSION`: older saves then keep their unlocked waves and start an empty
score table. So does a save without a version. Values that can't be right are left out. `Config.GAME_ID` decides where the save lives; changing it loses
everyone's progress.
