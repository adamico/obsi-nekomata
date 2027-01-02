-- The player ship: one button, two state machines' worth of behavior.
--
-- tap      reverses direction and fires, which heats the cannons; too much heat
--          burns the ship out
-- hold     slows down and charges; held too long, the charge burns out. Until a
--          press is long enough to be a hold, the ship carries on as before
-- release  a full charge fires a big shot, and the ship carries on its way
local Config = require("src.config")
local AchievementRules = require("src.achievement_rules")
local Audio = require("src.audio")
local Breakup = require("src.breakup")
local Bullet = require("src.bullet")
local Clock = require("src.clock")
local Fsm = require("src.fsm")
local ShipShape = require("src.ship_shape")
local Sprites = require("src.sprites")
local Timers = require("src.timers")
local Vfx = require("src.vfx")
local View = require("src.view")
local Waves = require("src.waves")

local Player = {}

local CONFIG = Config.PLAYER
local SPEEDS = Config.SPEEDS
local HEAT = Config.HEAT
local FLAME = Config.FLAME
local ARRIVAL = Config.ARRIVAL
local RAPID_FIRE = Config.POWERUPS.rapid_fire

-- From the ship's centre up to the top of the bar, clear of the shield.
local HEAT_BAR = {width = 21, height = 2, offset_y = -18}

-- The FSM event sent when each timer runs out.
local TIMER_EVENTS = {
   entry = "start_entry",
   pacifist = "start_firing",
   hold = "hold",
   charge = "charge_complete",
   burnout = "burn",
   cooldown = "cool",
   exit = "complete_exit",
}

local INPUT_STATES = {moving = true, charging = true, charged = true, burnout = true}
local MOVING_STATES = INPUT_STATES
-- Burnout is missing: nothing fires until it ends.
local ARMED_STATES = {moving = true, charging = true, charged = true}

---@param speed number pixels per second
---@param name string of the new speed, a key of Config.SPEEDS
---@return number rate pixels per second squared, negative to slow down
function Player.acceleration(speed, name)
   local target = SPEEDS[name]
   return (target.speed - speed) / target.accel
end

local function start_acceleration(p, name)
   local target = SPEEDS[name]
   p.target_vx = target.speed * p.dir
   p.accel_rate = Player.acceleration(math.abs(p.vx), name)
   p.timers.accel = target.accel
end

---@param p table
---@param dir integer -1 for left, 1 for right
local function turn(p, dir)
   if dir == p.dir then return end
   p.dir = dir
   p.timers.lean = CONFIG.lean_duration
end

---@class Ship
---@field state string of the ship's machine
---@field timers table<string, number>
---@field x number the centre of the hitbox
---@field y number
---@field last_x number? before the last step, nil after a jump to another place
---@field last_y number?
---@field vx number pixels per second
---@field target_vx number
---@field accel_rate number
---@field dir integer -1 for left, 1 for right
---@field press_dir integer the direction when the button went down
---@field button_held boolean
---@field size number the hitbox's radius
---@field health integer
---@field charge_time number seconds since the last Charge began, not slowed by slow motion
---@field heat number
---@field heat_cued boolean whether the Heat Cue has sounded since the cannons were cool
---@field powerups {timers: table<string, number>}
---@field shape integer
---@field morph_from integer
---@field volley {kind: string, shots: table, left: integer}? shots of a rapid fire volley still to come
---@field muzzle_flash_size number? of the last shot
---@field recoil_size integer pixels, of the last shot

-- Drops the shots of a rapid fire volley that are still to come.
function Player.stop_volley(p)
   p.volley = nil
end

-- Back to the centre between waves. Only health and what a last Treasure gave carry over.
local function reset(p)
   p.x, p.y = Config.FIELD.center_x, CONFIG.y
   View.forget(p)
   p.dir = math.random(2) == 1 and -1 or 1
   p.press_dir = p.dir
   p.vx, p.target_vx, p.accel_rate = SPEEDS.normal.speed * p.dir, SPEEDS.normal.speed * p.dir, 0
   p.button_held = false
   p.charge_time = 0
   p.heat, p.heat_cued = 0, false
   p.timers = {}
   p.recoil_size = 0
   Player.stop_volley(p)
end

-- Whether a tap would fire a shot. The cannons are dimmed while it wouldn't.
function Player.can_fire(p)
   return ARMED_STATES[p.state] == true
end

local function frame(p)
   if p.state == "charging" or p.state == "charged" then return ShipShape.charging_frame(p) end
   return ShipShape.moving_frame(p)
end

-- The height of the ship's tip, where shots and the charge effect start.
local function tip_y(p, y)
   return (y or p.y) - Sprites.ship_tip(frame(p))
end

-- Fires from height `y`.
local function shoot(p, y, kind, volley)
   Bullet.spawn(p.x, y, kind, "player", volley)
   local config = Config.BULLETS[kind]
   p.timers.muzzle_flash = 3 / 60
   p.muzzle_flash_size = config.flash
   p.timers.recoil = CONFIG.recoil_duration
   p.recoil_size = config.recoil
   Audio.play(config.sound, p.x)
end

---@param p Ship
local function heat_up(p)
   p.heat = math.min(p.heat + HEAT.per_tap, HEAT.limit)
   if p.heat < HEAT.warning or p.heat_cued then return end
   p.heat_cued = true
   Audio.play("heat_high", p.x)
end

-- With rapid fire, the first shot of a volley, which heats the cannons as much as a
-- single shot does. The powerups count when the button is let go, so running out
-- doesn't change a volley. A volley that is still firing makes way for the new shot.
-- `y` is the tip of the frame that was on screen when the button was let go.
local function fire_tap(p, y)
   AchievementRules.turn(State.game)
   if not Player.can_fire(p) then return end
   local rapid, piercing = Timers.active(p.powerups, "rapid_fire"), Timers.active(p.powerups, "piercing")
   local kind = piercing and "piercing" or rapid and "rapid_fire" or "normal"
   local volley = Bullet.new_volley()
   Player.stop_volley(p)
   shoot(p, y, kind, volley)
   heat_up(p)
   if rapid then
      p.volley = {kind = kind, shots = volley, left = RAPID_FIRE.shots - 1}
      p.timers.volley = RAPID_FIRE.interval
   end
end

-- The tip of the charging frame, which the ship has just left when a charge is let go.
local function charging_tip_y(p)
   return p.y - Sprites.ship_tip(ShipShape.charging_frame(p))
end

---@param wave integer
local function start_fight_music(wave)
   if Waves.is_boss(wave) then
      Audio.play_song("boss", "steady")
   else
      Audio.play_song(Waves.song(wave), Waves.song_section(wave))
   end
end

local machine = Fsm.new(
   "launch:pre_entry>moving,start_entry:pre_entry>pacifist,start_firing:pacifist>moving,hold:moving>charging,"
   -- letting go of a hold that burned out does nothing
   .."release:charging|charged>moving,charge_complete:charging>charged,"
   .."burn:charged>burnout,overheat:moving>burnout,cool:burnout>moving,"
   .."exit:*>exiting,complete_exit:exiting>pre_entry,destroy:*>destroyed",
   {
      pre_entry = reset,
      exiting = function(p)
         Player.stop_volley(p)
         Audio.stop_charge()
         p.timers.exit = CONFIG.exit_duration
      end,
      pacifist = function(p)
         p.timers.pacifist = CONFIG.pacifist_duration
         start_fight_music(State.game.wave)
      end,
      moving = function(p, from)
         Audio.stop_charge()
         if from == "burnout" then p.heat = 0 end
         if from == "charging" then
            turn(p, -p.press_dir)
            fire_tap(p, charging_tip_y(p))
         elseif from == "charged" then
            AchievementRules.release_charge(State.game)
            shoot(p, charging_tip_y(p), "charged")
         end
         start_acceleration(p, "normal")
      end,
      charging = function(p)
         p.timers.charge = CONFIG.charge_duration
         p.charge_time = 0
         Audio.play_charge("charging", p.x)
         start_acceleration(p, "charging")
      end,
      charged = function(p)
         Audio.stop_charge()
         p.timers.burnout = CONFIG.burnout_duration
         start_acceleration(p, "normal")
      end,
      burnout = function(p)
         Player.stop_volley(p)
         p.heat = HEAT.limit -- whatever caused the burnout, the bar counts it down
         p.timers.cooldown = CONFIG.cooldown_duration
         Audio.play_charge("burnout", p.x)
         start_acceleration(p, "burnout")
      end,
      destroyed = function(p)
         Player.stop_volley(p)
         Audio.stop_charge()
         p.timers = {}
      end,
   }
)

function Player.new()
   local p = {state = "pre_entry", health = CONFIG.health, size = CONFIG.size}
   p.powerups = {timers = {}} -- the time left of rapid fire and piercing; src/powerup.lua counts it down
   reset(p)
   ShipShape.reset(p)
   return p
end

function Player.enter(p)
   p.timers.entry = CONFIG.entry_duration
end

---Puts a new ship under control at once, without an entry.
---@param p Ship
---@param x number
---@param dir integer -1 for left, 1 for right
function Player.launch(p, x, dir)
   p.x, p.dir = x, dir
   p.vx = SPEEDS.normal.speed * dir
   machine:send(p, "launch")
end

function Player.exit(p)
   machine:send(p, "exit")
end

---Breaks the ship up where it is.
---@param p table
function Player.destroy(p)
   Breakup.start("ship", "ship", frame(p), p.x, p.y)
   Vfx.double_burst(p.x, p.y, Config.SHIP_DESTRUCTION, gfx.COLOR_RED)
   machine:send(p, "destroy")
end

---@param p table
---@return boolean
function Player.is_destroyed(p)
   return p.state == "destroyed"
end

-- Whether the ship is on the field, rather than waiting, fading in or fading out.
function Player.is_on_field(p)
   return p.state ~= "pre_entry" and p.state ~= "exiting" and not Player.is_destroyed(p)
end

---@param p table
---@return boolean
function Player.is_vulnerable(p)
   return Player.is_on_field(p) and not Timers.active(p, "invincible")
end

-- Whether the player controls the ship.
function Player.is_in_play(p)
   return INPUT_STATES[p.state] == true
end

-- Runs with the button, before the timers, so that shots are whole intervals apart.
local function continue_volley(p)
   local volley = p.volley
   if not volley or Timers.active(p, "volley") then return end
   shoot(p, tip_y(p), volley.kind, volley.shots)
   p.timers.volley = RAPID_FIRE.interval
   volley.left -= 1
   if volley.left == 0 then Player.stop_volley(p) end
end

-- Let go before the press became a hold.
local function quick_tap(p)
   local y = tip_y(p)
   p.timers.hold = 0
   turn(p, -p.press_dir)
   fire_tap(p, y)
   start_acceleration(p, "normal")
end

local function read_button(p, held)
   if not INPUT_STATES[p.state] or held == p.button_held then return end
   p.button_held = held
   if held then
      if p.state ~= "moving" then return end
      p.press_dir = p.dir
      p.timers.hold = CONFIG.hold_delay
   elseif Timers.active(p, "hold") then
      quick_tap(p)
   else
      machine:send(p, "release")
   end
   -- after the tap, so that the shot which overheats the cannons still fires
   if p.heat >= HEAT.limit then machine:send(p, "overheat") end
end

-- Burnout takes the heat from its limit to nothing in the time it lasts.
local function cool_down(p, dt)
   local cooling = p.state == "burnout" and HEAT.limit / CONFIG.cooldown_duration or HEAT.cooling
   p.heat = math.max(p.heat - cooling * dt, 0)
   if p.heat < HEAT.rearm then p.heat_cued = false end
end

---@param p Ship
local function update_charge_sound(p)
   if p.state ~= "charging" or p.timers.charge == CONFIG.charge_duration then return end
   p.charge_time += Clock.STEP
   Audio.bend_charge(1 - p.timers.charge / CONFIG.charge_duration, p.charge_time)
end

local function move(p, dt)
   if not MOVING_STATES[p.state] then return end
   if Timers.active(p, "accel") then p.vx = (math.abs(p.vx) + p.accel_rate * dt) * p.dir end
   p.x += p.vx * dt
end

---@param x number of a ship
---@param dir integer -1 for left, 1 for right
---@return number x the nearest one on the field
---@return integer dir away from an edge that the ship has passed
function Player.bounce(x, dir)
   local lo, hi = CONFIG.size, Config.FIELD.right - CONFIG.size
   if x > hi then return hi, -1 end
   if x < lo then return lo, 1 end
   return x, dir
end

---@param p Ship
local function stay_on_field(p)
   local x, dir = Player.bounce(p.x, p.dir)
   p.x = x
   if dir == p.dir then return end
   turn(p, dir)
   p.vx = math.abs(p.vx) * dir
   p.target_vx = -p.target_vx
end

local function update_timers(p, dt)
   Timers.update(p, dt, function(_, name)
      if name == "accel" then
         p.vx = p.target_vx
      elseif TIMER_EVENTS[name] then
         machine:send(p, TIMER_EVENTS[name])
      end
   end)
end

-- Timers run before the ship moves, so a state's speed lasts exactly as long as
-- the state does. `dt` is less than one in slow motion; the button is read
-- all the same, so no press is lost.
-- `button_samples` are those of src/input.lua.
function Player.update(p, button_samples, dt)
   for _, held in ipairs(button_samples) do read_button(p, held) end
   continue_volley(p)
   ShipShape.update(p)
   cool_down(p, dt)
   update_timers(p, dt)
   update_charge_sound(p)
   move(p, dt)
   stay_on_field(p)
end

---@param p table
---@return number alpha of a ship that isn't on the field, 0 while it waits to enter
local function presence(p)
   if Timers.active(p, "entry") then return 1 - p.timers.entry / CONFIG.entry_duration end
   if Timers.active(p, "exit") then return p.timers.exit / CONFIG.exit_duration end
   return 0
end

local function sheet(p)
   if p.state == "burnout" and View.blink(4 / 60) then return "burnout" end
   return not Player.can_fire(p) and "dimmed" or nil
end

---@param p table
---@return integer pixels below its place that the ship is drawn
local function recoil(p)
   if not Timers.active(p, "recoil") then return 0 end
   return math.ceil(p.recoil_size * p.timers.recoil / CONFIG.recoil_duration)
end

---@type table<string, {outer: integer, core: integer}>
local FLAME_COLORS = {
   normal = {outer = gfx.COLOR_BLUE, core = gfx.COLOR_WHITE},
   hold = {outer = gfx.COLOR_BLUE, core = gfx.COLOR_WHITE},
   burnout = {outer = gfx.COLOR_RED, core = gfx.COLOR_ORANGE},
}

---@param p table
---@return string a key of Config.FLAME.lengths
local function flame_kind(p)
   if p.state == "burnout" then return "burnout" end
   return (p.state == "charging" or p.state == "charged") and "hold" or "normal"
end

---@param p table
---@param x number the ship's centre, as drawn
---@param y number
local function draw_flame(p, x, y)
   local kind = flame_kind(p)
   local colors = FLAME_COLORS[kind]
   local flicker = math.floor(View.time() * FLAME.flicker_rate) % FLAME.flicker_steps - FLAME.flicker_steps // 2
   local length = FLAME.root_length + FLAME.lengths[kind] + flicker
   for row = 0, length - 1 do
      local left = 1 - row / length
      local half = math.min(FLAME.half_width, math.floor(FLAME.taper * left + 0.5))
      local row_y = y + FLAME.root_y + row
      local alpha = util.lerp(FLAME.last_alpha, FLAME.first_alpha, left)
      View.rect_fill(x - half, row_y, 2 * half + 1, 1, colors.outer, alpha)
      if left > 1 - FLAME.core_share then
         local core = half // 2
         View.rect_fill(x - core, row_y, 2 * core + 1, 1, colors.core, FLAME.core_alpha * left)
      end
   end
end

---@param p table
function Player.draw(p)
   if Player.is_destroyed(p) then return end
   local x, y = View.position(p)
   y += recoil(p)
   local lean = Timers.active(p, "lean") and CONFIG.lean_shift * p.dir or 0
   local blinks_off = Timers.active(p, "invincible") and not Timers.active(p, "flash")
      and p.timers.invincible % (8 / 60) <= 2 / 60
   if not Player.is_on_field(p) then
      local shown = presence(p)
      if shown > 0 then View.sprite("ship", frame(p), x, y, nil, nil, shown, lean) end
      return
   end
   if blinks_off then return end
   draw_flame(p, x, y)
   if Timers.active(p, "flash") then
      View.sprite("ship", frame(p), x, y, "silhouette", gfx.COLOR_WHITE, 1, lean)
   else
      View.sprite("ship", frame(p), x, y, sheet(p), nil, 1, lean)
   end
end

local function draw_charge(p, x, y)
   local progress = 1 - (p.timers.charge or 0) / CONFIG.charge_duration
   local charged = p.state == "charged"
   local warning = charged and p.timers.burnout <= CONFIG.burnout_warning
   local converging = warning and gfx.COLOR_RED or charged and gfx.COLOR_WHITE or gfx.COLOR_BLUE
   local hot = warning and View.blink(15 / 60)
   local glow = Config.CHARGE_GLOW
   local halo_radius = util.lerp(glow.first_radius, glow.last_radius, progress)
   View.glow(x, y, halo_radius, hot and gfx.COLOR_RED or gfx.COLOR_BLUE, glow.alpha * progress)
   for i = 0, 23 do
      local distance = 16 * (1 - (View.time() * 2 + i * 0.08) % 1)
      local angle = i / 24 * 2 * math.pi
      View.dot(x + math.cos(angle) * distance, y + math.sin(angle) * distance, converging)
   end
   View.circ_fill(x, y, 6 * progress, hot and gfx.COLOR_RED or gfx.COLOR_BLUE)
   View.circ_fill(x, y, 3 * progress, hot and gfx.COLOR_PINK or gfx.COLOR_WHITE)
end

-- Above the ship and its shield, for as long as there is heat.
local function draw_heat(p, x, y)
   if p.heat <= 0 or not Player.is_in_play(p) then return end
   local color = gfx.COLOR_ORANGE
   if p.state == "burnout" then
      color = gfx.COLOR_RED
   elseif p.heat >= HEAT.warning then
      color = View.blink(8 / 60) and gfx.COLOR_RED or gfx.COLOR_WHITE
   end
   local left, top = x - HEAT_BAR.width // 2, y + HEAT_BAR.offset_y
   View.rect_fill(left, top, HEAT_BAR.width, HEAT_BAR.height, gfx.COLOR_DARK_GRAY)
   View.rect_fill(left, top, math.ceil(HEAT_BAR.width * p.heat / HEAT.limit), HEAT_BAR.height, color)
end

---@param p table
---@param x number the ship's centre, as drawn
---@param y number
local function draw_arrival(p, x, y)
   local progress = presence(p)
   for i = 0, ARRIVAL.lights - 1 do
      local start = ARRIVAL.first_distance + i % ARRIVAL.rings * ARRIVAL.ring_gap
      local distance = start * (1 - progress)
      local angle = i / ARRIVAL.lights * 2 * math.pi + progress * ARRIVAL.turn
      local color = i % 2 == 0 and gfx.COLOR_WHITE or gfx.COLOR_BLUE
      local alpha = util.lerp(ARRIVAL.first_alpha, 1, progress)
      View.dot(x + math.cos(angle) * distance, y + math.sin(angle) * distance, color, ARRIVAL.light_size, alpha)
   end
   local glow = ARRIVAL.glow
   local radius = util.lerp(glow.first_radius, glow.last_radius, progress)
   View.glow(x, y, radius, gfx.COLOR_BLUE, glow.alpha * math.sin(progress * math.pi))
end

---@param p table
function Player.draw_fx(p)
   if Player.is_destroyed(p) then return end
   local x, y = View.position(p)
   local tip = tip_y(p, y)
   if Timers.active(p, "entry") then draw_arrival(p, x, y) end
   if p.state == "charging" or p.state == "charged" then draw_charge(p, x, tip) end
   draw_heat(p, x, y)
   if Timers.active(p, "muzzle_flash") then View.circ_fill(x, tip, p.muzzle_flash_size, gfx.COLOR_WHITE) end
   if p.state == "burnout" then
      for _ = 1, 6 do
         local angle, distance = math.random() * 2 * math.pi, math.random() * 12
         View.dot(x + math.cos(angle) * distance, y + math.sin(angle) * distance, gfx.COLOR_RED, 2)
      end
   end
end

return Player
