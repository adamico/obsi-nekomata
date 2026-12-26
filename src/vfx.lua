-- Particles, smoke, bursts and floating text. Purely cosmetic; shockwaves live in combat.lua.
local Config = require("src.config")
local Random = require("src.random")
local Timers = require("src.timers")
local View = require("src.view")

local Vfx = {}

local TEXT_SPEED, TEXT_DURATION = 60, 0.5
local SHAKE_DURATION = 0.15
local PUFF, BURST = Config.PUFF, Config.BURST
local spread = Random.spread

-- `fade` is an optional list of colors walked through over the last frames.
function Vfx.particles(count, x, y, speed_x, speed_y, life, color, fade)
   local particles = State.game.particles
   for _ = 1, count do
      particles[#particles + 1] = {
         x = x + spread(4), y = y + spread(4),
         vx = spread(speed_x), vy = spread(speed_y),
         life = life, full_life = life, color = color, fade = fade,
      }
   end
end

function Vfx.sparks(count, x, y, speed, life)
   Vfx.particles(count, x, y, speed, speed, life, gfx.COLOR_RED, {
      gfx.COLOR_WHITE, gfx.COLOR_YELLOW, gfx.COLOR_LIGHT_GRAY, gfx.COLOR_BLUE,
   })
end

---@class Burst
---@field x number
---@field y number
---@field radius number at its widest
---@field color integer
---@field duration number
---@field timers {life: number}
---@field dead boolean?

---@param x number
---@param y number
---@param radius number at its widest
---@param duration number seconds
---@param color integer
function Vfx.burst(x, y, radius, duration, color)
   local bursts = State.game.bursts
   bursts[#bursts + 1] = {
      x = x, y = y, radius = radius, color = color, duration = duration, timers = {life = duration},
   }
end

---A wide white burst with a smaller colored one inside.
---@param x number
---@param y number
---@param sizes DoubleBurst
---@param inner_color integer
function Vfx.double_burst(x, y, sizes, inner_color)
   local outer, inner = sizes.outer_burst, sizes.inner_burst
   Vfx.burst(x, y, outer.radius, outer.duration, gfx.COLOR_WHITE)
   Vfx.burst(x, y, inner.radius, inner.duration, inner_color)
end

function Vfx.text(x, y, text, color)
   text = tostring(text)
   local texts = State.game.texts
   x = util.clamp(x, 2, Config.FIELD.right - 2 - View.text_width(text))
   texts[#texts + 1] = {x = x, y = y, text = text, color = color, life = TEXT_DURATION}
end

---@class Puff of smoke
---@field x number
---@field y number
---@field color integer
---@field timers {life: number}
---@field dead boolean?

---@param x number
---@param y number
---@param color integer
function Vfx.smoke(x, y, color)
   local puffs = State.game.puffs
   puffs[#puffs + 1] = {x = x, y = y, color = color, timers = {life = PUFF.duration}}
end

---@class Shake
---@field strength number the furthest the field moves, in pixels
---@field x integer
---@field y integer
---@field timers {shake: number}

---Shakes the field, in place of any shake still running.
---@param strength number in pixels
function Vfx.shake(strength)
   State.game.shake = {strength = strength, x = 0, y = 0, timers = {shake = SHAKE_DURATION}}
end

---@param game table
---@param dt number
local function update_shake(game, dt)
   local shake = game.shake
   if not shake then return end
   Timers.update(shake, dt)
   if not Timers.active(shake, "shake") then
      game.shake = nil
      return
   end
   local reach = shake.strength * shake.timers.shake / SHAKE_DURATION
   shake.x, shake.y = util.round(spread(reach)), util.round(spread(reach))
end

---@param effect Burst|Puff
local function expire(effect)
   effect.dead = true
end

---@param game table
---@param dt number seconds, not slowed by slow motion
function Vfx.update(game, dt)
   update_shake(game, dt)
   -- most particles are what is left of enemies and shots, so they slow with them
   local particle_dt, text_dt = game.time_scale.enemies, game.time_scale.effects
   for _, p in ipairs(game.particles) do
      p.x += p.vx * particle_dt
      p.y += p.vy * particle_dt
      p.life -= particle_dt
      if p.fade then p.color = p.fade[math.max(1, #p.fade - p.life // (10 / 60))] end
      p.dead = p.life <= 0
   end
   for _, puff in ipairs(game.puffs) do
      puff.y -= PUFF.rise_speed * particle_dt
      Timers.update(puff, particle_dt, expire)
   end
   for _, burst in ipairs(game.bursts) do Timers.update(burst, particle_dt, expire) end
   for _, t in ipairs(game.texts) do
      t.y -= TEXT_SPEED * text_dt
      t.life -= text_dt
      t.dead = t.life < 0
   end
end

---@param life number seconds left
---@param full_life number
---@param share number the share of its life spent fading
---@return number alpha
local function fade_out(life, full_life, share)
   return util.clamp(life / (full_life * share), 0, 1)
end

---@param game table
function Vfx.draw_particles(game)
   for _, p in ipairs(game.particles) do
      local x, y = View.position(p)
      View.dot(x, y, p.color, 2, fade_out(p.life, p.full_life, Config.FADES.particle))
   end
end

---@param game table
function Vfx.draw_smoke(game)
   for _, puff in ipairs(game.puffs) do
      local x, y = View.position(puff)
      local left = puff.timers.life / PUFF.duration
      View.circ_fill(x, y, util.lerp(PUFF.last_radius, PUFF.first_radius, left), puff.color, PUFF.alpha * left)
   end
end

---@param game table
function Vfx.draw_bursts(game)
   for _, burst in ipairs(game.bursts) do
      local left = burst.timers.life / burst.duration
      local radius = burst.radius * util.lerp(BURST.first_share, 1, math.sqrt(1 - left))
      View.circ_fill(burst.x, burst.y, radius, burst.color, BURST.alpha * left)
      View.circ_fill(burst.x, burst.y, radius * BURST.core_share, burst.color, BURST.core_alpha * left)
   end
end

---@param game table
function Vfx.draw_texts(game)
   for _, t in ipairs(game.texts) do
      local x, y = View.position(t)
      View.text(t.text, x, y, t.color, fade_out(t.life, TEXT_DURATION, Config.FADES.text))
   end
end

return Vfx
