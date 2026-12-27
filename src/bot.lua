local Config = require("src.config")
local Player = require("src.player")

local Bot = {}

local SHOT_SIZE = Config.BULLETS.normal.size

---@class Bot what the bot of the Demo remembers from one step to the next
---@field down boolean whether it keeps the button down

---@return Bot
function Bot.new()
   return {down = false}
end

---@param game Game
---@return boolean
local function has_enemy_in_line(game)
   local ship = game.player
   for _, e in ipairs(game.enemies) do
      if e.y < ship.y and math.abs(e.x - ship.x) <= e.size + SHOT_SIZE then return true end
   end
   return false
end

---@param game Game
---@return boolean
local function wants_tap(game)
   local ship = game.player
   return Player.can_fire(ship) and ship.heat == 0 and has_enemy_in_line(game)
end

---Call it once in every step.
---@param bot Bot
---@param game Game it only looks at it
---@return boolean down whether the button is down in this step
function Bot.is_button_down(bot, game)
   bot.down = not bot.down and wants_tap(game)
   return bot.down
end

return Bot
