local Bot = require("src.bot")
local Clock = require("src.clock")
local Config = require("src.config")
local Game = require("src.game")
local Hud = require("src.hud")
local Powerup = require("src.powerup")
local Timers = require("src.timers")
local View = require("src.view")

local CONFIG = Config.DEMO
local LABEL_Y, PROMPT_Y = 8, 172

---@type Act
local Demo = {}

---@class DemoMemory
---@field bot Bot
---@field timers {fight: number} the time left of this Demo
---@field powerup string what the ship started with

---@param last string? what the ship started with last time
---@return string
local function pick_powerup(last)
   local others = {}
   for _, kind in ipairs(CONFIG.powerups) do
      if kind ~= last then others[#others + 1] = kind end
   end
   return others[math.random(#others)]
end

---@param wave integer
---@param powerup string
---@return Game game its first Enemy has just flown in
local function start_fight(wave, powerup)
   local game = Game.new("demo", wave)
   State.game = game
   Powerup.apply(game, powerup)
   game.timers.next_wave = Clock.STEP
   repeat Game.step(game, {false}, Clock.STEP) until game.enemies[1]
   return game
end

function Demo.enter()
   local last = State.attract.demo
   local powerup = pick_powerup(last and last.powerup)
   start_fight(CONFIG.wave, powerup)
   State.attract.demo = {bot = Bot.new(), timers = {fight = CONFIG.duration}, powerup = powerup}
end

---@param demo DemoMemory
---@param game Game
---@return boolean
local function goes_on(demo, game)
   if game.state == "ship_destroyed" then return not game.over end
   return game.state == "combat" and Timers.active(demo, "fight")
end

---@param dt number
---@return boolean
function Demo.update(dt)
   local demo, game = State.attract.demo, State.game
   Game.step(game, {Bot.is_button_down(demo.bot, game)}, dt)
   Timers.update(demo, dt)
   return goes_on(demo, game)
end

function Demo.draw()
   Game.draw_field(State.game)
   Game.draw_panels(State.game)
   View.text_center("Demo", LABEL_Y, gfx.COLOR_WHITE)
   Hud.draw_press_prompt(PROMPT_Y)
end

function Demo.leave()
   State.game = nil
end

return Demo
