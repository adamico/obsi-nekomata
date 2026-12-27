local Config = require("src.config")
local Enemy = require("src.enemy")
local Game = require("src.game")
local Hud = require("src.hud")
local Player = require("src.player")
local Stars = require("src.stars")
local Timers = require("src.timers")
local View = require("src.view")

local Tutorial = {}

local CONFIG = Config.TUTORIAL
local CAPTION_Y, DETAIL_Y, PROMPT_Y = 6, 34, 178
local BUTTON = {x = Config.FIELD.center_x, y = 72, base_radius = 14, cap_radius = 10, travel = 6, ring_radius = 18}
local ROUNDING = 1e-6

---@class TutorialProgress
---@field step integer the place in Config.TUTORIAL.steps
---@field timers {step: number} seconds left of this step
---@field held boolean whether the button is down

---@param target TargetConfig
local function place_target(target)
   local e = Enemy.spawn(target.kind, 0, 0, target.entry)
   e.x, e.y = e.x + target.x - e.home_x, target.y
   e.home_x, e.home_y = target.x, target.y
   e.drop_chance = 0
end

---@param progress TutorialProgress
---@param step integer
local function start_step(progress, step)
   progress.step = step
   progress.timers.step = CONFIG.steps[step].duration
   for _, target in ipairs(CONFIG.steps[step].targets) do place_target(target) end
end

---@param press PressConfig
---@param time number seconds since the step began
---@return boolean
local function is_held(press, time)
   local since = time - press.at + ROUNDING
   if since < 0 then return false end
   if press.count == 1 then return since < press.held end
   return since // press.interval < press.count and since % press.interval < press.held
end

function Tutorial.enter()
   State.game = Game.new("tutorial", 1)
   State.game.timers = {}
   Player.launch(State.game.player, CONFIG.start_x, CONFIG.start_dir)
   State.attract.tutorial = {step = 0, timers = {}, held = false}
   start_step(State.attract.tutorial, 1)
end

---@param dt number
---@return boolean
function Tutorial.update(dt)
   local progress = State.attract.tutorial
   local step = CONFIG.steps[progress.step]
   progress.held = is_held(step.press, step.duration - progress.timers.step)
   Game.step(State.game, {progress.held}, dt)
   Timers.update(progress, dt)
   if Timers.active(progress, "step") then return true end
   if progress.step == #CONFIG.steps then return false end
   start_step(progress, progress.step + 1)
   return true
end

---@param held boolean
local function draw_button(held)
   local x, y = BUTTON.x, BUTTON.y
   local cap_y = held and y or y - BUTTON.travel
   if held then View.circ(x, y, BUTTON.ring_radius, gfx.COLOR_YELLOW) end
   View.circ_fill(x, y + 2, BUTTON.base_radius, gfx.COLOR_DARK_GRAY)
   View.circ_fill(x, y, BUTTON.base_radius, gfx.COLOR_LIGHT_GRAY)
   for side_y = y, cap_y + 1, -1 do View.circ_fill(x, side_y, BUTTON.cap_radius, gfx.COLOR_DARK_PURPLE) end
   View.circ_fill(x, cap_y, BUTTON.cap_radius, gfx.COLOR_RED)
end

function Tutorial.draw()
   local progress = State.attract.tutorial
   local step = CONFIG.steps[progress.step]
   Game.draw_field(State.game)
   Stars.draw_border(State.sky)
   View.text_center(step.caption, CAPTION_Y, gfx.COLOR_YELLOW, 2)
   View.text_center(step.detail, DETAIL_Y, gfx.COLOR_WHITE)
   draw_button(progress.held)
   Hud.draw_press_prompt(PROMPT_Y)
end

function Tutorial.leave()
   State.attract.tutorial = nil
end

return Tutorial
