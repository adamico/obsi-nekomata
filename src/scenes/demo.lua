local Bot = require("src.bot")
local Clock = require("src.clock")
local Config = require("src.config")
local Game = require("src.game")
local Hud = require("src.hud")
local Powerup = require("src.powerup")
local Timers = require("src.timers")
local View = require("src.view")
local Waves = require("src.waves")

local CONFIG = Config.DEMO
local LABEL_Y, PROMPT_Y = 8, 172

---@type Act
local Demo = {}

---@class DemoMemory
---@field bot Bot
---@field timers {fight: number} the time left of this Demo
---@field fight integer its place in the configuration's fights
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

---@param last integer? the place of the last fight
---@return integer place of the next one
local function next_fight(last)
   return (last or 0) % #CONFIG.fights + 1
end

---@param fight DemoFight
---@param powerup string
local function start_fight(fight, powerup)
   local game = Game.new("demo", fight.wave)
   State.game = game
   Powerup.apply(game, powerup)
   game.timers.next_wave = Clock.STEP
   repeat Game.step(game, {false}, Clock.STEP) until game.enemies[1]
   if fight.boss_health then
      local boss = game.enemies[1]
      boss.health = boss.max_health * fight.boss_health
   end
end

function Demo.enter()
   local last = State.attract.demo
   local fight = next_fight(last and last.fight)
   local powerup = pick_powerup(last and last.powerup)
   start_fight(CONFIG.fights[fight], powerup)
   State.attract.demo = {
      bot = Bot.new(), timers = {fight = CONFIG.duration}, fight = fight, powerup = powerup,
   }
end

---Keeps the Boss's Wave from being cleared.
---@param game Game
local function hold_boss_wave_open(game)
   if Waves.is_boss(game.wave) and game.formation_ready and not game.spawn_queue[1] then
      game.spawn_queue[1] = {timers = {delay = math.huge}}
   end
end

---@param game Game
---@return boolean
local function is_boss_exploding(game)
   if game.wreck then return true end
   for _, piece in ipairs(game.pieces) do
      if piece.kind == "boss" then return true end
   end
   return false
end

---@param demo DemoMemory
---@param game Game
---@return boolean
local function goes_on(demo, game)
   if is_boss_exploding(game) then return true end
   if game.state == "ship_destroyed" then return not game.over end
   return game.state == "combat" and Timers.active(demo, "fight")
end

---@param dt number
---@return boolean
function Demo.update(dt)
   local demo, game = State.attract.demo, State.game
   Game.step(game, {Bot.is_button_down(demo.bot, game)}, dt)
   hold_boss_wave_open(game)
   Timers.update(demo, dt)
   if game.wreck then demo.timers.fight = 0 end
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
