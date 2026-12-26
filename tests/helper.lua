local Audio = require("src.audio")
local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local Enemy = require("src.enemy")
local Hud = require("src.hud")
local Input = require("src.input")
local Player = require("src.player")
local Powerup = require("src.powerup")
local View = require("src.view")

local Helper = {}

-- A game in the middle of an empty wave, with the ship under control.
function Helper.new_game(wave)
   State = {
      time = 0,
      step_progress = 0,
      input = Input.new(),
      records = {scores = {0, 0, 0, 0, 0}, max_wave = 1},
      selected_wave = wave or 1,
   }
   GamePlay.enter()
   local game = State.game
   game.state = "combat"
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

-- An enemy in this state, in place at x, y or in the top row's middle. In the state
-- "still" it can be hit but does nothing: don't step the game with it.
function Helper.place(kind, state, x, y)
   local e = Enemy.spawn(kind, 0, 5, "center")
   e.state = state
   e.x, e.y = x or e.x, y or e.y
   e.home_x, e.home_y = e.x, e.y
   return e
end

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
---@field call string the engine function, such as "synth.sfx" or "music.loop"
---@field name string|nil the instrument or the piece of music, nil for a sound or song started before the recording
---@field row integer|nil the row a song starts at or moves to, counting from 0
---@field pan number|nil where a sound effect was last placed, from -1 on the left to 1 on the right

---@param folder string
---@param data table
---@return string
local function file_name(folder, data)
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

---Moves the playing songs, while `Helper.record_sounds` runs. The engine doesn't in `nekomata check`.
---@param row integer counting from 0
---@param step integer|nil counting from 0
function Helper.set_song_clock(row, step)
   song_clock.row, song_clock.step = row, step or 0
end

---Does what a live reload does to the songs and to the variables of `src/audio.lua`.
function Helper.reload_audio()
   song.stop_all()
   package.loaded["src.audio"] = nil
   for name, value in pairs(require("src.audio")) do Audio[name] = value end
   package.loaded["src.audio"] = Audio
end

---Records each sound that starts or stops during `run`. The engine still gets every call.
---@param run fun()
---@return SoundCall[] calls oldest first
function Helper.record_sounds(run)
   local calls, voices, starts, songs = {}, {}, {}, {}
   local function record(call, name, row) calls[#calls + 1] = {call = call, name = name, row = row} end
   local function starting_voice(call, start)
      return function(instrument)
         local id = start(instrument)
         voices[id] = file_name("instruments", instrument)
         record(call, voices[id])
         starts[id] = calls[#calls]
         return id
      end
   end
   local function named(call, engine_call, names)
      return function(id, row)
         record(call, names and names[id] or not names and id or nil, row)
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
      [music] = {
         play = named("music.play", music.play),
         loop = named("music.loop", music.loop),
         stop = named("music.stop", music.stop),
      },
      [song] = {
         compile = function(data)
            local handle = compile(data)
            songs[handle] = file_name("songs", data)
            return handle
         end,
         play = named("song.play", function(handle, row)
            song_clock.row, song_clock.step = nil, nil
            return play(handle, row)
         end, songs),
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

---How often this sound effect starts during `run`.
---@param name string
---@param run fun()
---@return integer
function Helper.count_sounds(name, run)
   return Helper.count_calls(Helper.record_sounds(run), "synth.sfx", name)
end

-- The frames of the ship that Player.draw shows now, none while it blinks.
function Helper.drawn_frames(p)
   local frames = {}
   Helper.with_patched(View, {
      sprite = function(_, frame) frames[#frames + 1] = frame or "none" end,
   }, function() Player.draw(p) end)
   return frames
end

-- The texts that Hud.draw puts over the field, as {text, y}, from top to bottom.
-- The engine has no drawing functions outside _draw, so these stand in for them.
function Helper.field_messages(game)
   local messages = {}
   local function text(value, x, y)
      if x >= 0 and x < 320 then messages[#messages + 1] = {text = value, y = y} end
   end
   local function nothing() end
   Helper.with_patched(
      gfx, {text = text, text_ex = text, rect_fill = nothing, sspr_ex = nothing, img_sspr_ex = nothing},
      function() Hud.draw(game) end
   )
   table.sort(messages, function(a, b) return a.y < b.y end)
   return messages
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
