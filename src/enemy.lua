-- Enemies fly in, wait for the formation to fill up, then loop their behavior.
--
-- entering > waiting > active, and for divers: active > diving > returning > active.
-- `machine` below has the transitions, and STATES what each state does in a step.
local Config = require("src.config")
local Audio = require("src.audio")
local BossDamage = require("src.boss_damage")
local Bullet = require("src.bullet")
local Clock = require("src.clock")
local Difficulty = require("src.difficulty")
local Fsm = require("src.fsm")
local Player = require("src.player")
local Sprites = require("src.sprites")
local Timers = require("src.timers")
local View = require("src.view")

local Enemy = {}

local FIELD, FORMATION, SHARED = Config.FIELD, Config.FORMATION, Config.ENEMY
local TRAIL = SHARED.trail
local TRAIL_DURATION = TRAIL.copies * TRAIL.delay + 2 * Clock.STEP
---@type number the height at which a Diver turns back
Enemy.TURN_BACK_Y = FIELD.bottom - SHARED.return_margin
local FLYING = {diving = true, returning = true}
local ROUNDING = 1e-9

-- Frames of an enemy's sprite, in the order they sit on the sheet.
local OPEN, LOOK_RIGHT, LOOK_LEFT, CLOSED, OPENING, HALF_OPEN = 0, 1, 2, 3, 4, 5
local ARRIVAL = {frames = {OPENING, HALF_OPEN, OPEN}, duration = 8 / 60}
local IDLE = {frames = {OPEN, LOOK_RIGHT, OPEN, LOOK_LEFT}, duration = 15 / 60}

-- Where each entry style starts. `margin` keeps the enemy out of sight.
local ENTRIES = {
   from_top = function(e, margin) return e.home_x, -margin end,
   from_left = function(e, margin) return -margin, e.home_y end,
   from_right = function(e, margin) return FIELD.width + margin, e.home_y end,
   random = function(_, margin) return math.random(0, FIELD.right), -margin end,
   center = function(e) return e.home_x, e.home_y end,
}

---@class Enemy
---@field kind string a key of Config.ENEMIES
---@field state string of the enemies' machine
---@field timers table<string, number>
---@field x number the centre of the hitbox
---@field y number
---@field vx number pixels per second
---@field vy number
---@field size number the hitbox's radius
---@field row integer in the Formation
---@field col integer
---@field entry string its Entry Style
---@field home_x number
---@field home_y number
---@field health number
---@field max_health number
---@field of_layout boolean? whether the Wave's layout brought it, unlike the Treasure and the Boss's minions
---@field drop_chance number of a powerup when it is killed
---@field step integer of its behavior
---@field step_time number seconds since that step began
---@field settled_time number seconds since it reached its place
---@field stored integer shots inside an Absorber
---@field spitting boolean?
---@field warned boolean? its Attack Warning is over
---@field trail TrailPoint[]
---@field pulse number? how far the glow of a Boss's core is into its beats, in radians
---@field drop table? the powerup it left
---@field dead boolean?

---@param e Enemy
function Enemy.config(e)
   return Config.ENEMIES[e.kind]
end

-- A number from the config, or the value in this wave of the
-- Config.DIFFICULTY field it names.
local function scaled(value)
   return type(value) == "string" and Difficulty.current(value) or value
end

function Enemy.spawn(kind, row, col, entry)
   local config = Config.ENEMIES[kind]
   local health = scaled(config.health)
   local e = {
      kind = kind,
      row = row, col = col,
      entry = entry,
      home_x = config.home_x or FORMATION.x + col * FORMATION.spacing_x,
      home_y = config.home_y or FORMATION.y + row * FORMATION.spacing_y,
      vx = 0, vy = 0,
      size = config.size,
      health = health, max_health = health,
      drop_chance = config.drop or 0,
      state = "entering",
      step = 1,
      step_time = 0,
      timers = {},
      stored = 0,
      trail = {}, ---@type TrailPoint[]
      settled_time = 0, -- seconds since it reached its place, for the animation
   }
   e.x, e.y = ENTRIES[entry](e, math.max(FORMATION.entry_margin, e.size))
   local enemies = State.game.enemies
   enemies[#enemies + 1] = e
   return e
end

-- Moves towards a point; returns true once there.
local function fly_to(e, x, y, speed)
   local dx, dy = x - e.x, y - e.y
   local distance = math.sqrt(dx * dx + dy * dy)
   if distance < speed then
      e.x, e.y = x, y
      return true
   end
   e.x += dx / distance * speed
   e.y += dy / distance * speed
end

local function is_taken(enemies, row, col)
   for _, e in ipairs(enemies) do
      if not e.dead and e.row == row and e.col == col then return true end
   end
   return false
end

-- A random free place for a minion, or nil when there is none left.
local function free_minion_cell(enemies)
   local free = {}
   for row = FORMATION.minion_rows[1], FORMATION.minion_rows[2] do
      for col = 0, FORMATION.columns - 1 do
         if not is_taken(enemies, row, col) then free[#free + 1] = {row = row, col = col} end
      end
   end
   return free[1] and free[math.random(#free)]
end

---@param e Enemy
---@param y number the height the shot starts from
---@return table bullet
local function shoot_from(e, y)
   Audio.play("enemy_shot", e.x)
   return Bullet.spawn_enemy_shot(e.x, y)
end

---@param e Enemy
---@return table bullet
local function shoot(e)
   return shoot_from(e, e.y)
end

local function shoot_aimed(e, game)
   local bullet = shoot(e)
   local dx, dy = game.player.x - e.x, game.player.y - e.y
   local distance = math.sqrt(dx * dx + dy * dy)
   local speed = Difficulty.current("bullet_speed")
   bullet.vx, bullet.vy = dx / distance * speed, dy / distance * speed
end

---@param shot fun(e: table, game: table)
---@return fun(e: table, game: table)
local function with_recoil(shot)
   return function(e, game)
      e.timers.recoil = SHARED.recoil_duration
      shot(e, game)
   end
end

local function spawn_minion(e, game)
   local cell = free_minion_cell(game.enemies)
   if not cell then return end
   local minion = Enemy.spawn(math.random(2) == 1 and "p" or "k", cell.row, cell.col, "center")
   minion.x, minion.y = e.x, e.y
end

-- Does something at once, then again every `rate` seconds for as long as the
-- action lasts.
local function repeating(name, rate, act)
   return function(e, game)
      if Timers.active(e, name) then return end
      e.timers[name] = scaled(Enemy.config(e)[rate])
      act(e, game)
   end
end

-- How long a behavior's step lasts in the wave being played.
local function step_duration(step)
   return scaled(step[2]) * (step[3] or 1)
end

-- Joins the behavior part of the way through its idle, which spreads the
-- formation's actions out. The boss, which starts with an attack, does all of it.
local function start_behavior(e)
   local behavior = Enemy.config(e).behavior
   if not behavior then return end
   e.step, e.step_time = 1, 0
   if behavior[1][1] ~= "idle" then return end
   local head_start = SHARED.idle_head_start
   e.step_time = step_duration(behavior[1]) * (head_start + math.random() * (1 - head_start))
end

local machine = Fsm.new(
   "arrive:entering>waiting,start:waiting>active,dive:active>diving,turn_back:diving>returning,rejoin:returning>active",
   {
      waiting = function(e)
         if not Player.is_destroyed(State.game.player) then Audio.play("settle", e.x) end
      end,
      active = function(e)
         start_behavior(e)
         local speed = Enemy.config(e).speed
         if speed then e.vx = speed * (math.random(2) == 1 and -1 or 1) end
      end,
      diving = function(e) Audio.play("dive", e.x) end,
   }
)

-- `warns` actions blink for a moment before `run`. `chance` is rolled every
-- frame until it lets the warning start.
local ACTIONS = {
   idle = {},
   shoot = {warns = true, run = with_recoil(shoot)},
   shoot_aimed = {warns = true, run = with_recoil(shoot_aimed)},
   dive = {
      warns = true,
      chance = "dive_chance",
      run = function(e) machine:send(e, "dive") end,
   },
   shoot_loop = {run = repeating("shoot", "shoot_rate", shoot)},
   spawn_minions = {run = repeating("spawn", "spawn_rate", spawn_minion)},
}

-- Returns true while the action is still held back by its warning.
local function warn(e, action, dt)
   if not action.warns or e.warned then return false end
   if Timers.active(e, "warning") then return true end
   if not action.chance or math.random() < Difficulty.current(action.chance) * dt * 60 then
      e.timers.warning = SHARED.warning_duration
      Audio.play("attack_warning", e.x)
   end
   return true
end

local function run_behavior(e, game, dt)
   if Player.is_destroyed(game.player) then return end
   local behavior = Enemy.config(e).behavior
   if not behavior then return end
   local action = ACTIONS[behavior[e.step][1]]
   if warn(e, action, dt) then return end
   e.warned = false
   if action.run then action.run(e, game) end
   e.step_time += dt
   -- what comes with a warning happens once, however slowly time passes
   if action.warns or e.step_time >= step_duration(behavior[e.step]) - ROUNDING then
      e.step_time = 0
      e.step = e.step % #behavior + 1
   end
end

local function patrol(e, dt)
   local margin = Enemy.config(e).patrol_margin
   local lo, hi = margin, FIELD.right - margin
   e.x += e.vx * dt
   if (e.x > hi and e.vx > 0) or (e.x < lo and e.vx < 0) then e.vx = -e.vx end
   e.x = util.clamp(e.x, lo, hi)
end

local STATES = {
   entering = function(e, _, dt)
      if fly_to(e, e.home_x, e.home_y, FORMATION.fly_in_speeds[e.entry] * dt) then machine:send(e, "arrive") end
   end,
   waiting = function(e, game)
      if Enemy.config(e).sway then e.x = e.home_x + game.sway_x end
      if game.formation_ready and game.player.state == "moving" then machine:send(e, "start") end
   end,
   active = function(e, game, dt)
      if Enemy.config(e).sway then e.x = e.home_x + game.sway_x else patrol(e, dt) end
      run_behavior(e, game, dt)
   end,
   diving = function(e, game, dt)
      if Enemy.config(e).chases then
         local x = e.x + util.sign(game.player.x - e.x) * SHARED.chase_speed * dt
         e.x = util.clamp(x, e.size, FIELD.right - e.size)
      end
      e.y += Difficulty.current("dive_speed") * dt
      if e.y > Enemy.TURN_BACK_Y then machine:send(e, "turn_back") end
   end,
   returning = function(e, game, dt)
      if fly_to(e, e.home_x + game.sway_x, e.home_y, SHARED.return_speed * dt) then machine:send(e, "rejoin") end
   end,
}

-- An absorber that has been left alone for a while spits everything back.
local function spit(e, game)
   if Player.is_destroyed(game.player) or e.stored < 1 or Timers.active(e, "spit") then return end
   shoot_from(e, e.y + e.size + 2)
   e.stored -= 1
   e.spitting = e.stored > 0
   e.timers.spit = Enemy.config(e).spit_interval
end

function Enemy.store_bullet(e, count)
   local config = Enemy.config(e)
   if e.stored >= config.max_stored then return false end
   e.stored += count
   if not e.spitting then e.timers.spit = config.spit_delay end
   return true
end

local TIMER_CALLBACKS = {
   warning = function(e) e.warned = true end,
}

---@class TrailPoint a place where an enemy has flown, oldest first in its trail
---@field x number
---@field y number
---@field time number the enemy's `settled_time` when it was there

---@param e table
local function update_trail(e)
   local trail = e.trail
   if FLYING[e.state] then trail[#trail + 1] = {x = e.x, y = e.y, time = e.settled_time} end
   while trail[1] and trail[1].time < e.settled_time - TRAIL_DURATION do table.remove(trail, 1) end
end

function Enemy.update(game)
   local dt = game.time_scale.enemies
   for _, e in ipairs(game.enemies) do
      if not e.dead then
         if e.state ~= "entering" then
            e.settled_time += dt
         end
         STATES[e.state](e, game, dt)
         update_trail(e)
         if Enemy.config(e).shows_damage then BossDamage.update(e, dt) end
         spit(e, game)
         Timers.update(e, dt, function(_, name)
            if TIMER_CALLBACKS[name] then TIMER_CALLBACKS[name](e) end
         end)
      end
   end
end

-- The sprite frame that shows what the enemy is doing: closed while it flies in,
-- opening once on arrival, then looking around.
function Enemy.frame(e)
   if not Sprites.MAP[e.kind].animated then return 0 end
   if e.state == "entering" then return CLOSED end
   local time = e.settled_time + ROUNDING
   local arrival = time // ARRIVAL.duration + 1
   if arrival <= #ARRIVAL.frames then return ARRIVAL.frames[arrival] end
   local idle_time = time - #ARRIVAL.frames * ARRIVAL.duration
   return IDLE.frames[idle_time // IDLE.duration % #IDLE.frames + 1]
end

-- `x, y` is the middle of the edge the bar or the dots go next to.
local function draw_health(e, x, y, width)
   local full = e.max_health
   if e.health >= full then return end
   View.rect_fill(x - width / 2, y - 4, width, 2, gfx.COLOR_RED)
   View.rect_fill(x - width / 2, y - 4, width * math.max(e.health, 0) / full, 2, gfx.COLOR_GREEN)
end

local function draw_stored(e, x, y)
   for i = 0, e.stored - 1 do View.dot(x - e.stored * 2 + i * 4, y + 2, gfx.COLOR_YELLOW, 2) end
end

---@param e table
---@return boolean
local function warning_visible(e)
   local progress = 1 - (e.timers.warning or 0) / SHARED.warning_duration
   return Timers.active(e, "warning") and SHARED.warning_blinks * progress ^ 2 % 1 < 0.5
end

---@param trail TrailPoint[]
---@param time number
---@return number? x nil when it wasn't flying at that time
---@return number? y
local function trail_place(trail, time)
   for i = 2, #trail do
      local from, to = trail[i - 1], trail[i]
      if from.time <= time and time < to.time then
         local progress = (time - from.time) / (to.time - from.time)
         return util.lerp(from.x, to.x, progress), util.lerp(from.y, to.y, progress)
      end
   end
end

---@param e table
---@param dt number seconds that passed for enemies in the last step
local function draw_trail(e, dt)
   local now = e.settled_time - (1 - State.step_progress) * dt
   for i = TRAIL.copies, 1, -1 do
      local x, y = trail_place(e.trail, now - i * TRAIL.delay)
      if x and y then
         local alpha = util.lerp(TRAIL.first_alpha, TRAIL.last_alpha, (i - 1) / (TRAIL.copies - 1))
         View.sprite(e.kind, Enemy.frame(e), x, y, nil, nil, alpha)
      end
   end
end

---@param e table
---@return integer pixels above its place
local function recoil_height(e)
   return math.ceil(SHARED.recoil * (e.timers.recoil or 0) / SHARED.recoil_duration)
end

---@param e table
---@return number x
---@return number y
local function drawn_position(e)
   local config = Enemy.config(e)
   local x, y = View.position(e)
   if config.glow then x, y = View.bobbing_position(e, config.glow) end
   if config.shows_damage then y = y + BossDamage.shudder(e) end
   return x, y - recoil_height(e)
end

---@param game table
function Enemy.draw(game)
   for _, e in ipairs(game.enemies) do
      local glow = Enemy.config(e).glow
      if glow then View.bobbing_glow(e, glow, gfx.COLOR_YELLOW) end
   end
   for _, e in ipairs(game.enemies) do draw_trail(e, game.time_scale.enemies) end
   for _, e in ipairs(game.enemies) do
      local frame = Enemy.frame(e)
      local x, y = drawn_position(e)
      if Timers.active(e, "flash") then
         View.sprite(e.kind, frame, x, y, "silhouette", gfx.COLOR_WHITE)
      elseif warning_visible(e) then
         View.sprite(e.kind, frame, x, y, "silhouette", gfx.COLOR_PEACH)
      else
         View.sprite(e.kind, frame, x, y)
      end
      if Enemy.config(e).shows_damage then BossDamage.draw_glow(e, x, y) end
      local _, _, w, h = Sprites.frame(e.kind, frame)
      draw_stored(e, x, y + h / 2)
      draw_health(e, x, y - h / 2, w)
   end
end

return Enemy
