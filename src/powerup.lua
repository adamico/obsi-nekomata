local Config = require("src.config")
local Audio = require("src.audio")
local Player = require("src.player")
local Score = require("src.score")
local Timers = require("src.timers")
local Vfx = require("src.vfx")
local View = require("src.view")

local Powerup = {}

local DROP = Config.POWERUP_DROP

function Powerup.spawn(x, y, kind)
   local powerups = State.game.powerups
   local powerup = {
      x = x, y = y, vx = 0, vy = -DROP.rise_speed, size = DROP.size, kind = kind,
      timers = {rise = DROP.rise_duration},
   }
   powerups[#powerups + 1] = powerup
   Audio.play("powerup_drop", x)
   return powerup
end

-- Returns the powerup, or nil if there is none.
function Powerup.maybe_drop(x, y, chance)
   if math.random() >= chance then return end
   return Powerup.spawn(x, y, Config.POWERUP_TYPES[math.random(#Config.POWERUP_TYPES)])
end

-- Collecting an active powerup again restarts its time.
function Powerup.apply(game, kind)
   local config, player = Config.POWERUPS[kind], game.player
   if kind == "health" then
      player.health = math.min(player.health + config.health, Config.PLAYER.health)
   elseif kind == "shield" then
      game.shield = {
         x = player.x, y = player.y, size = config.size, health = config.health,
         timers = {duration = config.duration},
      }
   else
      player.powerups.timers[kind] = config.duration
   end
end

---@param game Game loses its active powerups, but not the health they gave
function Powerup.end_active(game)
   game.player.powerups.timers = {}
   game.shield = nil
end

-- Seconds left of rapid fire, piercing or the shield; 0 without it.
function Powerup.time_left(game, kind)
   if kind == "shield" then return game.shield and game.shield.timers.duration or 0 end
   return game.player.powerups.timers[kind] or 0
end

function Powerup.collect(game, powerup)
   Powerup.apply(game, powerup.kind)
   Score.reward(game, powerup.x, powerup.y, DROP.score)
   Vfx.text(powerup.x, powerup.y, DROP.score, gfx.COLOR_WHITE)
   Audio.play("powerup", powerup.x)
   powerup.dead = true
end

local function pull_towards(powerup, player)
   local dx = player.x - powerup.x
   local distance = util.vec_dist(powerup, player)
   powerup.near = distance < DROP.magnet_range / 2
   powerup.vx = 0
   if distance > 0 and distance < DROP.magnet_range then
      powerup.vx = (dx < 0 and -1 or 1) * math.min(DROP.magnet_speed, DROP.magnet_pull / math.abs(dx + 0.1))
   end
end

local function start_falling(powerup)
   powerup.vy = DROP.fall_speed
end

---@param game table
---@param p table
---@param dt number
local function drift(game, p, dt)
   local player = game.player
   local collectable = not Player.is_destroyed(player)
   p.x += p.vx * dt
   p.y += p.vy * dt
   Timers.update(p, dt, start_falling)
   if collectable then pull_towards(p, player) end
   if collectable and util.vec_dist(p, player) <= p.size + player.size then
      Powerup.collect(game, p)
   elseif p.y > Config.FIELD.bottom + DROP.lost_below then
      p.dead = true
   end
end

---@param powerup table flies to the ship from now on, wherever the ship goes, and is collected there
function Powerup.deliver(powerup)
   powerup.timers = {delivery = DROP.delivery_duration}
end

---@param game Game
---@param p table
---@param dt number
local function fly_to_ship(game, p, dt)
   local share = math.min(1, dt / p.timers.delivery)
   p.x = util.lerp(p.x, game.player.x, share)
   p.y = util.lerp(p.y, game.player.y, share)
   Timers.update(p, dt, function() Powerup.collect(game, p) end)
end

---@param game Game
function Powerup.update(game)
   for _, p in ipairs(game.powerups) do
      local move = Timers.active(p, "delivery") and fly_to_ship or drift
      move(game, p, game.time_scale.effects)
   end
end

---@param game Game
---@return table<string, number> seconds left of each powerup that runs out, by kind
local function times_left(game)
   local left = {}
   for kind, config in pairs(Config.POWERUPS) do
      if config.duration then left[kind] = Powerup.time_left(game, kind) end
   end
   return left
end

---@param left number seconds
---@return boolean
local function is_ending(left)
   return left < Config.POWERUP_ENDING
end

---@param game Game
---@param before table<string, number> what `times_left` returned before this step
local function cue_endings(game, before)
   for kind, left in pairs(times_left(game)) do
      if is_ending(left) and not is_ending(before[kind]) then Audio.play("powerup_ending", game.player.x) end
   end
end

-- Runs what the ship has collected. Its time stands still while the ship is not in
-- play, so that a powerup delivered at the end of a wave is whole in the next one.
function Powerup.update_active(game)
   local player, shield, dt = game.player, game.shield, game.time_scale.ship
   if shield then shield.x, shield.y = player.x, player.y end
   if not Player.is_in_play(player) then return end
   local before = times_left(game)
   Timers.update(player.powerups, dt)
   if shield then
      Timers.update(shield, dt, function(_, name)
         if name == "duration" then game.shield = nil end
      end)
   end
   cue_endings(game, before)
end

function Powerup.draw(game)
   local glow = Config.BOBBING_GLOWS.powerup
   for _, p in ipairs(game.powerups) do View.bobbing_glow(p, glow, gfx.COLOR_WHITE) end
   for _, p in ipairs(game.powerups) do
      local x, y = View.bobbing_position(p, glow)
      local flash = p.near and View.blink(8 / 60)
      View.sprite(p.kind, 0, x, y, flash and "silhouette" or nil, flash and gfx.COLOR_WHITE or nil)
   end
end

---@param game table
---@return table? shield while the ship is on the field, where it shows and can be hit
function Powerup.raised_shield(game)
   return Player.is_on_field(game.player) and game.shield or nil
end

---@param game table
function Powerup.draw_shield(game)
   local shield = Powerup.raised_shield(game)
   if not shield then return end
   if is_ending(shield.timers.duration) and View.blink(12 / 60) then return end
   local x, y = View.position(shield)
   View.circ_fill(x, y, shield.size, gfx.COLOR_GREEN, Config.POWERUPS.shield.alpha)
   View.circ(x, y, shield.size, gfx.COLOR_GREEN)
end

return Powerup
