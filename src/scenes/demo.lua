local Bot = require("src.bot")
local Clock = require("src.clock")
local Config = require("src.config")
local Fsm = require("src.fsm")
local Game = require("src.game")
local Hud = require("src.hud")
local Powerup = require("src.powerup")
local Timers = require("src.timers")
local View = require("src.view")
local WaveFsm = require("src.wave_fsm")
local Waves = require("src.waves")

local CONFIG = Config.DEMO
local LABEL_Y, PROMPT_Y = 8, 172

local Demo = {}

---@class DemoMemory
---@field state "fighting"|"boss_exploding"|"ship_destroyed"|"over"
---@field bot Bot
---@field timers {fight: number} the time left of the fight
---@field fight integer its place in the configuration's fights
---@field powerup string what the ship started with

local machine = Fsm.new(
   "destroy_boss:fighting>boss_exploding,destroy_ship:fighting|boss_exploding>ship_destroyed,"
      .."time_up:fighting>over,finish:fighting|boss_exploding|ship_destroyed>over"
)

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
   if Waves.is_boss(fight.wave) then WaveFsm.hold_waves_open(game) end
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
      state = "fighting", bot = Bot.new(), timers = {fight = CONFIG.duration}, fight = fight, powerup = powerup,
   }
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

---@type table<string, fun(game: Game): string?> the event that the last step brings in each state
local EVENTS = {
   fighting = function(game)
      if game.wreck then return "destroy_boss" end
      if game.state == "ship_destroyed" then return "destroy_ship" end
      return game.state ~= "combat" and "finish" or nil
   end,
   boss_exploding = function(game)
      if is_boss_exploding(game) then return nil end
      return game.state == "ship_destroyed" and "destroy_ship" or "finish"
   end,
   ship_destroyed = function(game) return game.state == "over" and "finish" or nil end,
}

---@param dt number
---@return boolean
function Demo.update(dt)
   local demo, game = assert(State.attract.demo), assert(State.game)
   Game.step(game, {Bot.is_button_down(demo.bot, game)}, dt)
   local event = EVENTS[demo.state](game)
   if event then machine:send(demo, event) end
   Timers.update(demo, dt, function() machine:send(demo, "time_up") end)
   return demo.state ~= "over"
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
