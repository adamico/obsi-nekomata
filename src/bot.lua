local Clock = require("src.clock")
local Config = require("src.config")
local Fsm = require("src.fsm")
local Timers = require("src.timers")

local Bot = {}

local CONFIG = Config.BOT
local PLAYER, SPEEDS, FIELD = Config.PLAYER, Config.SPEEDS, Config.FIELD
local STEP = Clock.STEP
local BRAKING = (SPEEDS.normal.speed - SPEEDS.charging.speed) / SPEEDS.charging.accel
local SPEEDING_UP = (SPEEDS.normal.speed - SPEEDS.charging.speed) / SPEEDS.normal.accel
local TURN_BACK_Y = FIELD.bottom - Config.ENEMY.return_margin
local AIM_INTERVAL = 5 * STEP
local NEVER = math.huge

---@class SeenThing a shot or an Enemy
---@field x number
---@field y number
---@field vx number pixels per second
---@field vy number
---@field size number
---@field turn_back_time number? seconds until it turns back at the bottom of the field, for a Diver on its way down

---@class SeenShip
---@field state string
---@field x number
---@field dir integer
---@field speed number pixels per second
---@field heat number

---@class Sight what is on the field at one moment
---@field ship SeenShip
---@field enemies SeenThing[]
---@field shots SeenThing[] of the Enemies

---@class Bot what the bot of the Demo remembers from one step to the next
---@field state "watching"|"tapping"|"holding"
---@field timers {tap: number?, pause: number?} the time left of a Tap, and until the next press
---@field held_time number seconds since the Hold's press began
---@field sights Sight[] from the oldest, which it acts on, to the newest

---@alias Course number[] the x of the ship in each step after the sight

---@class CoursePlan what the bot could do with the button
---@field hold_at number? seconds after the sight, when a press that becomes a Hold begins
---@field turn_at number? seconds after the sight

local machine = Fsm.new("tap:watching>tapping,hold:watching>holding,let_go:tapping|holding>watching", {
   tapping = function(bot) bot.timers.tap = CONFIG.tap_duration end,
   holding = function(bot) bot.held_time = 0 end,
   watching = function(bot) bot.timers.pause = CONFIG.reaction_time + STEP end,
})

---@return Bot
function Bot.new()
   return {state = "watching", timers = {}, held_time = 0, sights = {}}
end

---@param thing table a shot or an Enemy
---@return SeenThing
local function see_thing(thing)
   return {
      x = thing.x, y = thing.y,
      vx = (thing.x - (thing.last_x or thing.x)) / STEP, vy = (thing.y - (thing.last_y or thing.y)) / STEP,
      size = thing.size,
   }
end

---@param e Enemy
---@return SeenThing
local function see_enemy(e)
   local seen = see_thing(e)
   if seen.vy > 0 then seen.turn_back_time = (TURN_BACK_Y - e.y) / seen.vy end
   return seen
end

---@param game Game
---@return Sight
local function look(game)
   local ship = game.player
   local sight = {
      ship = {
         state = ship.state, x = ship.x, dir = ship.dir, heat = ship.heat,
         speed = math.abs(ship.x - (ship.last_x or ship.x)) / STEP,
      },
      enemies = {}, shots = {},
   }
   for _, e in ipairs(game.enemies) do
      if e.state ~= "entering" then sight.enemies[#sight.enemies + 1] = see_enemy(e) end
   end
   for _, shot in ipairs(game.bullets) do
      if shot.owner == "enemy" then sight.shots[#sight.shots + 1] = see_thing(shot) end
   end
   return sight
end

---@param bot Bot
---@param game Game
---@return Sight? sight nil until its reaction time has passed once
local function delayed_sight(bot, game)
   local sights = bot.sights
   sights[#sights + 1] = look(game)
   if #sights <= CONFIG.reaction_time / STEP then return nil end
   return table.remove(sights, 1)
end

---@param value number
---@param target number
---@param change number
---@return number
local function approach(value, target, change)
   return value < target and math.min(value + change, target) or math.max(value - change, target)
end

---@param plan CoursePlan
---@param time number seconds after the sight
---@return boolean
local function is_slow(plan, time)
   local held = time - (plan.hold_at or NEVER)
   return time < (plan.turn_at or NEVER)
      and held >= PLAYER.hold_delay and held < PLAYER.hold_delay + PLAYER.charge_duration
end

---@param ship SeenShip
---@param plan CoursePlan
---@return Course
local function predict(ship, plan)
   local course = {}
   local x, dir, speed = ship.x, ship.dir, ship.speed
   local turn_step = plan.turn_at and math.floor(plan.turn_at / STEP + 0.5)
   for step = 1, CONFIG.foresight // STEP do
      if step == turn_step then dir = -dir end
      if is_slow(plan, step * STEP) then
         speed = approach(speed, SPEEDS.charging.speed, BRAKING * STEP)
      else
         speed = approach(speed, SPEEDS.normal.speed, SPEEDING_UP * STEP)
      end
      x += speed * dir * STEP
      if x > FIELD.right - PLAYER.size then dir = -1 elseif x < PLAYER.size then dir = 1 end
      course[step] = x
   end
   return course
end

---@param thing SeenThing
---@param reach number
---@return number first seconds after the sight, when it gets as near to the ship's height as `reach`
---@return number last
local function passing_time(thing, reach)
   local dy = PLAYER.y - thing.y
   if thing.vy == 0 then return math.abs(dy) <= reach and 0 or NEVER, NEVER end
   local middle, half = dy / thing.vy, reach / math.abs(thing.vy)
   if thing.turn_back_time then return middle - half, NEVER end
   return middle - half, middle + half
end

---@param thing SeenThing
---@param time number seconds after the sight
---@return number y
local function height_at(thing, time)
   local turned = time - (thing.turn_back_time or NEVER)
   if turned > 0 then return TURN_BACK_Y - Config.ENEMY.return_speed * turned end
   return thing.y + thing.vy * time
end

---@param course Course
---@param thing SeenThing
---@return number seconds after the sight until it hits the ship, or math.huge
local function hit_time(course, thing)
   local reach = thing.size + PLAYER.size + CONFIG.safety_margin
   local first, last = passing_time(thing, reach)
   if first > #course * STEP then return NEVER end
   for step = math.max(math.ceil(first / STEP), 1), math.min(last / STEP, #course) do
      local time = step * STEP
      local dx, dy = thing.x + thing.vx * time - course[step], height_at(thing, time) - PLAYER.y
      if dx * dx + dy * dy <= reach * reach then return time end
   end
   return NEVER
end

---@param course Course
---@param sight Sight
---@return number seconds from now until the ship is hit, or math.huge
local function time_left(course, sight)
   local first = NEVER
   for _, shot in ipairs(sight.shots) do first = math.min(first, hit_time(course, shot)) end
   for _, e in ipairs(sight.enemies) do first = math.min(first, hit_time(course, e)) end
   return first - CONFIG.reaction_time
end

---@param sight Sight
---@param course Course
---@param delay number seconds from now until the shot
---@param kind string of the shot, a key of Config.BULLETS
---@return boolean
local function will_hit(sight, course, delay, kind)
   local shot = Config.BULLETS[kind]
   local fired_at = CONFIG.reaction_time + delay
   local x = course[math.floor(fired_at / STEP + 0.5)]
   for _, e in ipairs(sight.enemies) do
      local time = fired_at + (PLAYER.y - e.y) / shot.speed
      if e.y < PLAYER.y and math.abs(e.x + e.vx * time - x) <= e.size + shot.size then return true end
   end
   return false
end

---@param sight Sight
---@param course Course without a turn
---@return boolean
local function will_hit_soon(sight, course)
   for delay = 0, CONFIG.patience, AIM_INTERVAL do
      if will_hit(sight, course, delay, "normal") then return true end
   end
   return false
end

---@param sight Sight
---@return number seconds until the ship is hit if a Hold begins now, or math.huge
local function time_left_in_hold(sight)
   return time_left(predict(sight.ship, {hold_at = CONFIG.reaction_time + STEP}), sight)
end

---@param sight Sight
---@return "tap"|"hold"|nil event nil to leave the button up
local function choose_press(sight)
   local ship = sight.ship
   if ship.state ~= "moving" then return nil end
   local straight = predict(ship, {})
   local turned = predict(ship, {turn_at = CONFIG.reaction_time + CONFIG.tap_duration + STEP})
   local safe_straight, safe_turned = time_left(straight, sight), time_left(turned, sight)
   if safe_straight <= CONFIG.alarm_time then
      if safe_turned > CONFIG.calm_time.tap then return "tap" end
      if safe_straight > CONFIG.urgent_time then return nil end
      if time_left_in_hold(sight) > math.max(safe_turned, safe_straight) then return "hold" end
      return safe_turned > safe_straight and "tap" or nil
   end
   if ship.heat <= CONFIG.tap_heat then
      local safe = safe_turned > CONFIG.calm_time.tap
      if safe and will_hit(sight, straight, CONFIG.tap_duration + STEP, "normal") then return "tap" end
      if will_hit_soon(sight, straight) then return nil end
   end
   return time_left_in_hold(sight) > CONFIG.calm_time.hold and "hold" or nil
end

---@param bot Bot
---@param sight Sight
---@return boolean
local function wants_release(bot, sight)
   if bot.held_time < CONFIG.tap_duration then return false end
   if bot.held_time >= CONFIG.longest_hold then return true end
   local ship = sight.ship
   local kept = predict(ship, {hold_at = CONFIG.reaction_time - bot.held_time})
   local safe = time_left(kept, sight)
   if ship.state == "charged" then
      return safe <= CONFIG.alarm_time or will_hit(sight, kept, STEP, "charged")
   end
   if safe > CONFIG.alarm_time then return false end
   return time_left(predict(ship, {turn_at = CONFIG.reaction_time + STEP}), sight) > safe
end

---@param bot Bot
---@param sight Sight
local function decide(bot, sight)
   if bot.state == "watching" and not Timers.active(bot, "pause") then
      local event = choose_press(sight)
      if event then machine:send(bot, event) end
   elseif bot.state == "holding" and wants_release(bot, sight) then
      machine:send(bot, "let_go")
   end
end

---Call it once in every step.
---@param bot Bot
---@param game Game it only looks at it
---@return boolean down whether the button is down in this step
function Bot.is_button_down(bot, game)
   Timers.update(bot, STEP, function(_, name)
      if name == "tap" then machine:send(bot, "let_go") end
   end)
   bot.held_time += STEP
   local sight = delayed_sight(bot, game)
   if sight then decide(bot, sight) end
   return bot.state ~= "watching"
end

return Bot
