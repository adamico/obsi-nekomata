local Breakup = require("src.breakup")
local Config = require("src.config")
local Random = require("src.random")
local Timers = require("src.timers")
local Vfx = require("src.vfx")
local View = require("src.view")

local Wreck = {}

local CONFIG = Config.WRECK
local EXPLOSION = CONFIG.explosion

---@class Wreck what is left of the Boss until it bursts, in `game.wreck`
---@field sprite string a name in Sprites.MAP
---@field frame integer
---@field x number the centre of the hitbox
---@field y number
---@field timers {burst: number, explosion: number}

---@param wreck Wreck
local function explode(wreck)
   local x = wreck.x + Random.spread(EXPLOSION.reach)
   local y = wreck.y + Random.spread(EXPLOSION.reach)
   local radius = util.lerp(EXPLOSION.min_radius, EXPLOSION.max_radius, math.random())
   local color = math.random(2) == 1 and gfx.COLOR_YELLOW or gfx.COLOR_ORANGE
   Vfx.burst(x, y, radius, EXPLOSION.duration, color)
   wreck.timers.explosion = EXPLOSION.interval
end

---@param game table
---@param sprite string a name in Sprites.MAP
---@param frame integer
---@param x number
---@param y number
function Wreck.start(game, sprite, frame, x, y)
   game.wreck = {sprite = sprite, frame = frame, x = x, y = y, timers = {burst = CONFIG.duration}}
   explode(game.wreck)
end

---@param wreck Wreck
---@param on_burst fun(game: table)
local function burst(wreck, on_burst)
   State.game.wreck = nil
   Breakup.start("boss", wreck.sprite, wreck.frame, wreck.x, wreck.y)
   Vfx.double_burst(wreck.x, wreck.y, CONFIG, gfx.COLOR_YELLOW)
   Vfx.shake(CONFIG.shake)
   on_burst(State.game)
end

local TIMER_CALLBACKS = {explosion = explode, burst = burst}

---@param game table
---@param on_burst fun(game: table) called once the wreck is gone
function Wreck.update(game, on_burst)
   if not game.wreck then return end
   Timers.update(game.wreck, game.time_scale.enemies, function(wreck, name) TIMER_CALLBACKS[name](wreck, on_burst) end)
end

---@param game table
function Wreck.draw(game)
   local wreck = game.wreck
   if not wreck then return end
   if View.blink(CONFIG.flash_period, CONFIG.duration - wreck.timers.burst) then
      View.sprite(wreck.sprite, wreck.frame, wreck.x, wreck.y, "silhouette", gfx.COLOR_PEACH, CONFIG.alpha)
   else
      View.sprite(wreck.sprite, wreck.frame, wreck.x, wreck.y, nil, nil, CONFIG.alpha)
   end
end

return Wreck
