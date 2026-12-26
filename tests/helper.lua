local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local Enemy = require("src.enemy")
local Input = require("src.input")
local Powerup = require("src.powerup")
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
   }
   GamePlay.enter()
   local game = State.game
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

---@class DrawCall what one engine call draws, in field coordinates, with any shake included
---@field call string the function's name in `gfx`
---@field x number? centre of a circle, top left of anything else
---@field y number?
---@field w number?
---@field h number?
---@field r number?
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

---@param calls DrawCall[]
---@param fields table<string, any> the values that a call must have
---@return DrawCall[]
function Helper.matching(calls, fields)
   local found = {}
   for _, call in ipairs(calls) do
      local matches = true
      for name, value in pairs(fields) do matches = matches and call[name] == value end
      if matches then found[#found + 1] = call end
   end
   return found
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
