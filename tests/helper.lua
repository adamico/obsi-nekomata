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
   Bullet.spawn(p.x + 8.5, 227, "normal", "enemy")
   Combat.update_bullets(game)
   Helper.equal(p.health, 3, what..", near miss")
   Bullet.spawn(p.x + 8, 227, "normal", "enemy")
   Combat.update_bullets(game)
   Helper.equal(p.health, 2, what..", hit")
end

return Helper
