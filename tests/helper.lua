local Achievements = require("src.achievements")
local Attract = require("src.attract")
local Audio = require("src.audio")
local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local Game = require("src.game")
local GamePlay = require("src.scenes.game_play")
local Enemy = require("src.enemy")
local Input = require("src.input")
local Online = require("src.online")
local Powerup = require("src.powerup")
local SecretCode = require("src.secret_code")
local Sprites = require("src.sprites")
local Stars = require("src.stars")
local View = require("src.view")

local Helper = {}

-- A game in the middle of an empty wave, with the ship under control.
function Helper.new_game(wave)
   State = {
      time = 0,
      step_progress = 0,
      input = Input.new(),
      sky = Stars.new(),
      records = {scores = {0, 0, 0, 0, 0}, max_wave = 1},
      selected_wave = wave or 1,
      save = {readable = true, unsaved = {}},
      online = Online.new(),
      identity = {posting = false},
      attract = Attract.new(),
      achievements = Achievements.load({}),
      secret_code = SecretCode.new(),
   }
   GamePlay.enter()
   local game = assert(State.game)
   game.state = "combat"
   Stars.calm(State.sky)
   game.wave = wave or 1
   -- keeps the wave from counting as cleared
   game.spawn_queue = {{timers = {delay = math.huge}}}
   local p = game.player
   local speed = Config.SPEEDS.normal.speed
   p.state, p.dir, p.vx, p.target_vx = "moving", 1, speed, speed
   return game
end

-- A run in which this wave starts with the next step.
function Helper.start_wave(wave)
   Helper.new_game(wave)
   GamePlay.enter()
   State.game.timers.next_wave = 1 / 60
   return State.game
end

function Helper.step(frames, held)
   for _ = 1, frames do
      State.input.samples = {held or false}
      State.time = State.time + 1 / 60
      Audio.update(1 / 60)
      GamePlay.update(1 / 60)
   end
end

---@param seconds number
---@return integer steps until a timer of this duration runs out
function Helper.steps(seconds)
   return math.ceil(seconds * 60 - 1e-6)
end

---Starts a game of this kind, in which the wave starts with the next step.
---@param kind GameKind
---@param wave integer
---@return Game
function Helper.start_game(kind, wave)
   Helper.new_game(wave)
   State.game = Game.new(kind, wave)
   State.game.timers.next_wave = 1 / 60
   return State.game
end

---Steps the game outside its scene, while the player's own button does the opposite.
---@param frames integer
---@param held boolean? whether the button is down for the ship
function Helper.fly(frames, held)
   for _ = 1, frames do
      State.input.samples, State.input.pressed = {not held}, {button = not held}
      State.time = State.time + 1 / 60
      Audio.update(1 / 60)
      Game.step(State.game, {held or false}, 1 / 60)
   end
end

---@param step fun(frames: integer)
---@param done fun(): any
---@param limit integer?
---@return integer steps
local function wait_until(step, done, limit)
   limit = limit or 600
   for steps = 0, limit do
      if done() then return steps end
      step(1)
   end
   error("still waiting after "..limit.." steps", 0)
end

---@param done fun(): any
---@param limit integer? the most steps to wait, 600 by default
---@return integer steps
function Helper.fly_until(done, limit)
   return wait_until(Helper.fly, done, limit)
end

---Steps the game until `done` holds.
---@param done fun(): any
---@param limit integer? the most steps to wait, 600 by default
---@return integer steps
function Helper.step_until(done, limit)
   return wait_until(Helper.step, done, limit)
end

---Holds the button until the ship is in this state.
---@param game Game
---@param state "charging"|"charged"|"burnout"
---@return integer steps
function Helper.hold_until(game, state)
   return wait_until(function(frames) Helper.step(frames, true) end, function() return game.player.state == state end)
end

-- An enemy in this state, in place at x, y or in the top row's middle. In the state
-- "still" it can be hit but does nothing: don't step the game with it.
function Helper.place(kind, state, x, y)
   local e = Enemy.spawn(kind, 0, 5, "center")
   e.state = state
   e.x, e.y = x or e.x, y or e.y
   e.home_x, e.home_y = e.x, e.y
   return e
end

---Lands a player's shot on an enemy.
---@param e Enemy
---@param kind string? a key of Config.BULLETS, "normal" by default
function Helper.shoot(e, kind)
   Bullet.spawn(e.x, e.y, kind or "normal", "player")
   Helper.step(1)
end

---Lands an enemy shot on the ship.
---@param game Game
---@param held boolean? whether the button is down
function Helper.hit_ship(game, held)
   Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
   Helper.step(1, held)
end

---Puts an enemy shot on the ship that destroys it in the next step.
---@param game Game
function Helper.doom_ship(game)
   local ship = game.player
   ship.health, ship.timers.invincible, game.shield = 1, 0, nil
   Bullet.spawn(ship.x, ship.y, "normal", "enemy")
end

---Destroys the ship with an enemy shot.
---@param game Game
---@param held boolean? whether the button is down
function Helper.lose_ship(game, held)
   Helper.doom_ship(game)
   Helper.step(1, held)
end

---Takes every enemy away, those still to come included, so that the next step ends the wave.
---@param game Game
function Helper.empty_wave(game)
   for _, e in ipairs(game.enemies) do e.dead = true end
   game.spawn_queue = {}
end

---@param game Game
function Helper.kill_everything(game)
   Helper.empty_wave(game)
   Helper.step(1)
end

---@param game Game
---@param owner "player"|"enemy"
---@return integer
function Helper.count_shots(game, owner)
   return #Helper.matching(game.bullets, {owner = owner})
end

---@class ShipShapeCase
---@field name string
---@field powerups string[]
---@field frame integer of the moving ship
---@field tip integer how far the ship's tip is above its centre
---@field charging_tip integer the same while it charges
---@field hull_bottom integer lowest row of the hull in the ship's middle column, below its centre

---@type ShipShapeCase[]
Helper.SHIP_SHAPES = {
   {name = "normal", powerups = {}, frame = 0, tip = 6, charging_tip = 5, hull_bottom = 4},
   {name = "piercing", powerups = {"piercing"}, frame = 6, tip = 11, charging_tip = 9, hull_bottom = 3},
   {name = "rapid fire", powerups = {"rapid_fire"}, frame = 12, tip = 10, charging_tip = 9, hull_bottom = 3},
   {
      name = "both", powerups = {"piercing", "rapid_fire"}, frame = 18, tip = 12, charging_tip = 11,
      hull_bottom = 3,
   },
}

-- Gives the ship these powerups, as if it had just collected them.
function Helper.arm(game, powerups)
   for _, kind in ipairs(powerups) do Powerup.apply(game, kind) end
end

-- Cuts the time of an active rapid fire or piercing powerup short.
function Helper.set_time_left(game, kind, frames)
   game.player.powerups.timers[kind] = frames / 60
end

-- Runs `run` with functions of `owner` replaced, given by name, and puts the
-- originals back even if it fails.
function Helper.with_patched(owner, replacements, run)
   local originals = {}
   for name in pairs(replacements) do originals[name] = owner[name] end
   for name, replacement in pairs(replacements) do owner[name] = replacement end
   local ok, message = pcall(run)
   for name in pairs(replacements) do owner[name] = originals[name] end
   if not ok then error(message, 0) end
end

---@class SoundCall
---@field call string the engine function, such as "synth.sfx" or "song.play"
---@field name string|nil the instrument, Song or Jingle, nil for a sound or song started before the recording
---@field row integer|nil the row a song starts at or moves to, counting from 0
---@field bpm number|nil the tempo a song starts at
---@field freq number|nil the pitch a sound effect starts at, in Hz
---@field pan number|nil where a sound effect was last placed, from -1 on the left to 1 on the right

---@param folder string
---@param data table what the file returns, or a table that inherits from it
---@return string
local function file_name(folder, data)
   data = (getmetatable(data) or {}).__index or data
   for module, loaded in pairs(package.loaded) do
      local name = loaded == data and module:match("^"..folder.."%.(.+)$")
      if name then return name end
   end
   error("a sound that no file in "..folder.."/ holds", 0)
end

---@param replacements table<table, table<string, function>>
---@param run fun()
local function with_all_patched(replacements, run)
   for owner, functions in pairs(replacements) do
      local inner = run
      run = function() Helper.with_patched(owner, functions, inner) end
   end
   run()
end

---@class SongClock
---@field row integer|nil the row every playing song is on, nil for the engine's own
---@field step integer|nil the step every track is on, nil for the engine's own
local song_clock = {}

---@param row integer where `Helper.record_sounds` puts the playing songs, counting from 0
---@param step integer|nil counting from 0
function Helper.set_song_clock(row, step)
   song_clock.row, song_clock.step = row, step or 0
end

---@param name string of a module
---@param ... string modules it uses that are loaded again too
---@return table module as a live reload would make it, while the tests keep the one they have
function Helper.reloaded(name, ...)
   local names, loaded = {name, ...}, {}
   for _, module in ipairs(names) do loaded[module], package.loaded[module] = package.loaded[module], nil end
   local fresh = require(name)
   for _, module in ipairs(names) do package.loaded[module] = loaded[module] end
   return fresh
end

---@param value any
---@return any copy what a live reload would keep of it
function Helper.copy_plain_data(value)
   local kind = type(value)
   assert(kind ~= "function" and kind ~= "userdata" and kind ~= "thread", "not plain data: "..kind)
   if kind ~= "table" then return value end
   assert(not getmetatable(value), "not plain data: a metatable")
   local copy = {}
   for key, item in pairs(value) do copy[key] = Helper.copy_plain_data(item) end
   return copy
end

function Helper.reload_audio()
   song.stop_all()
   package.loaded["src.audio"] = nil
   for name, value in pairs(require("src.audio")) do Audio[name] = value end
   package.loaded["src.audio"] = Audio
end

---@param run fun()
---@return SoundCall[] calls that start, move or stop a sound during `run`, oldest first
function Helper.record_sounds(run)
   local calls, voices, starts, songs, tempos = {}, {}, {}, {}, {}
   local function record(call, name, row) calls[#calls + 1] = {call = call, name = name, row = row} end
   local function starting_voice(call, start)
      return function(instrument)
         local id = start(instrument)
         voices[id] = file_name("instruments", instrument)
         record(call, voices[id])
         starts[id] = calls[#calls]
         starts[id].freq = instrument.freq
         return id
      end
   end
   local function named(call, engine_call, names)
      return function(id, row)
         record(call, names and names[id], row)
         return engine_call(id, row)
      end
   end
   local set_pan = synth.set_pan
   local compile, play = song.compile, song.play
   local engine_row, engine_position = song.row, song.position
   song_clock.row, song_clock.step = nil, nil
   with_all_patched({
      [synth] = {
         sfx = starting_voice("synth.sfx", synth.sfx),
         music = starting_voice("synth.music", synth.music),
         set_pan = function(id, pan)
            if starts[id] then starts[id].pan = pan end
            set_pan(id, pan)
         end,
         stop = named("synth.stop", synth.stop, voices),
         stop_all = named("synth.stop_all", synth.stop_all),
      },
      [song] = {
         compile = function(data)
            local handle = compile(data)
            songs[handle], tempos[handle] = file_name("songs", data), data.bpm
            return handle
         end,
         play = function(handle, row)
            song_clock.row, song_clock.step = nil, nil
            record("song.play", songs[handle], row)
            calls[#calls].bpm = tempos[handle]
            return play(handle, row)
         end,
         row = function(handle)
            local row = engine_row(handle)
            return row and song_clock.row or row
         end,
         position = function(handle, track)
            local row, entry, step = engine_position(handle, track)
            return row and song_clock.row or row, entry, step and song_clock.step or step
         end,
         jump = named("song.jump", song.jump, songs),
         stop = named("song.stop", song.stop, songs),
         stop_all = named("song.stop_all", song.stop_all),
      },
   }, run)
   return calls
end

---@param calls SoundCall[]
---@param call string
---@param name string|nil
---@return integer
function Helper.count_calls(calls, call, name)
   local count = 0
   for _, made in ipairs(calls) do
      if made.call == call and made.name == name then count = count + 1 end
   end
   return count
end

---@param name string a sound effect
---@param run fun()
---@return integer count of its starts during `run`
function Helper.count_sounds(name, run)
   return Helper.count_calls(Helper.record_sounds(run), "synth.sfx", name)
end

---@param calls SoundCall[]
---@return string names of the sound effects that start, oldest first, separated by spaces
function Helper.sound_names(calls)
   local names = {}
   for _, made in ipairs(Helper.matching(calls, {call = "synth.sfx"})) do names[#names + 1] = made.name end
   return table.concat(names, " ")
end

---@param freq number in Hz
---@return number semitones above F4
function Helper.semitones_above_f4(freq)
   return 12 * math.log(freq / 349.23, 2)
end

---@param seconds number that pass for the music alone
function Helper.wait_for_music(seconds)
   for _ = 1, math.floor(seconds * 60 + 0.5) do Audio.update(1 / 60) end
end

---@return boolean over false while a Jingle plays or waits for the beat
function Helper.is_jingle_over()
   return not State.jingle and not (State.song and State.song.waiting)
end

---@class DrawCall what one engine call draws, in field coordinates, with any shake included
---@field call string the function's name in `gfx`
---@field x number? centre of a circle, top left of anything else
---@field y number?
---@field w number?
---@field h number?
---@field r number?
---@field sx number? top left on the sprite sheet or the image
---@field sy number?
---@field scale number? of a text
---@field rotation number? radians
---@field text string?
---@field sprite string? a name in Sprites.MAP
---@field frame integer? the sprite's frame, counted from 0
---@field image string? a name in images/
---@field color integer? the tint of a sprite
---@field alpha number

---@type table<string, string[]> the parameters of each engine function that the scenes draw with
local DRAWING = {
   clear = {"color"},
   text = {"text", "x", "y", "color", "alpha"},
   text_ex = {"text", "x", "y", "scale", "rotation", "color", "alpha", "spacing"},
   rect_fill = {"x", "y", "w", "h", "color", "alpha"},
   circ_ex = {"x", "y", "r", "thickness", "color", "alpha"},
   circ_fill = {"x", "y", "r", "color", "alpha"},
   sspr_ex = {"sx", "sy", "sw", "sh", "x", "y", "w", "h", "flip_x", "flip_y", "rotation", "color", "alpha"},
   img_sspr = {"image", "sx", "sy", "w", "h", "x", "y", "alpha"},
   img_sspr_ex = {
      "image", "sx", "sy", "sw", "sh", "x", "y", "w", "h", "flip_x", "flip_y", "rotation", "color", "alpha",
   },
}

---@param sx number
---@param sy number
---@return string? name
---@return integer? frame
local function sprite_at(sx, sy)
   for name, s in pairs(Sprites.MAP) do
      local columns = (s.animated or name == "ship") and Sprites.FRAMES_PER_ROW or 1
      local rows = name == "ship" and #Sprites.SHIP_TIPS or 1
      local column, row = (sx - s.x) // s.step, (sy - s.y) // s.h
      if column >= 0 and column < columns and row >= 0 and row < rows then
         return name, row * Sprites.FRAMES_PER_ROW + column
      end
   end
end

---@param draw function a scene's `draw`, or any part of it
---@return DrawCall[] calls in drawing order
function Helper.record_draws(draw)
   local calls = {}
   local camera_x, camera_y = 0, 0
   local replacements = {
      camera = function(x, y) camera_x, camera_y = x or 0, y or 0 end,
   }
   for name, parameters in pairs(DRAWING) do
      replacements[name] = function(...)
         local call = {call = name}
         for i, parameter in ipairs(parameters) do call[parameter] = (select(i, ...)) end
         call.alpha = call.alpha or 1
         if call.x then
            call.x = call.x - camera_x + View.LEFT_PANEL.x
            call.y = call.y - camera_y + View.LEFT_PANEL.y
         end
         if name == "sspr_ex" or name == "img_sspr_ex" then call.sprite, call.frame = sprite_at(call.sx, call.sy) end
         calls[#calls + 1] = call
      end
   end
   Helper.with_patched(gfx, replacements, function()
      View.begin()
      draw()
   end)
   return calls
end

---@param draw function a scene's `draw`, or any part of it
---@param label string in a side panel
---@return string value the text under it
function Helper.panel_value(draw, label)
   local calls = Helper.record_draws(draw)
   for i, call in ipairs(calls) do
      if call.text == label then return calls[i + 1].text end
   end
   error("no "..label, 2)
end

---@param scene table
---@return string texts that the scene draws, one a line
function Helper.texts(scene)
   local texts = {}
   for _, call in ipairs(Helper.record_draws(scene.draw)) do texts[#texts + 1] = call.text end
   return table.concat(texts, "\n")
end

---@param scene table
---@param text string
---@return DrawCall? call the first one that holds the text
function Helper.find_text(scene, text)
   for _, call in ipairs(Helper.record_draws(scene.draw)) do
      if call.text and call.text:find(text, 1, true) then return call end
   end
end

---@generic T
---@param calls T[] draw calls, or anything else with fields
---@param fields table<string, any> the values that a call must have
---@return T[]
function Helper.matching(calls, fields)
   local found = {}
   for _, call in ipairs(calls) do
      local matches = true
      for name, value in pairs(fields) do matches = matches and call[name] == value end
      if matches then found[#found + 1] = call end
   end
   return found
end

---@param fields table<string, any> the values that a call must have
---@return DrawCall[] calls that draw the game play scene
function Helper.drawn(fields)
   return Helper.matching(Helper.record_draws(GamePlay.draw), fields)
end

---@param circles DrawCall[]
---@return DrawCall?
function Helper.widest(circles)
   local widest
   for _, circle in ipairs(circles) do
      if not widest or circle.r > widest.r then widest = circle end
   end
   return widest
end

function Helper.equal(actual, expected, what)
   if actual ~= expected then
      error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
   end
end

function Helper.near(actual, expected, what)
   if math.abs(actual - expected) > 0.01 then
      error(string.format("%s: expected about %s, got %s", what or "value", expected, actual), 2)
   end
end

---@param value any
---@return string text the same for equal data
local function describe(value)
   if type(value) ~= "table" then return tostring(value) end
   local parts = {}
   for key, field in pairs(value) do parts[#parts + 1] = tostring(key).."="..describe(field) end
   table.sort(parts)
   return "{"..table.concat(parts, " ").."}"
end

---@return string text the records, the Unsent Score, what is still to be sent or saved, and the save
function Helper.what_lasts()
   return describe({
      State.records, State.online.unsent or "none", State.online.wanted, State.identity, State.save,
      State.selected_wave, neko.load(),
   })
end

-- An enemy shot has a radius of 3 and the ship one of 5.
function Helper.assert_hitbox(game, what)
   local p = game.player
   p.health, p.timers.invincible = 3, 0
   Bullet.spawn(p.x + 8.5, p.y, "normal", "enemy")
   Combat.update_bullets(game)
   Helper.equal(p.health, 3, what..", near miss")
   Bullet.spawn(p.x + 8, p.y, "normal", "enemy")
   Combat.update_bullets(game)
   Helper.equal(p.health, 2, what..", hit")
end

return Helper
