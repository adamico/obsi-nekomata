-- Particles and floating text. Purely cosmetic; shockwaves live in combat.lua.
local Config = require("src.config")
local View = require("src.view")

local Vfx = {}

local TEXT_SPEED, TEXT_DURATION = 60, 0.5

local function spread(amount)
   return (math.random() * 2 - 1) * amount
end

-- `fade` is an optional list of colors walked through over the last frames.
function Vfx.particles(count, x, y, speed_x, speed_y, life, color, fade)
   local particles = State.game.particles
   for _ = 1, count do
      particles[#particles + 1] = {
         x = x + spread(4), y = y + spread(4),
         vx = spread(speed_x), vy = spread(speed_y),
         life = life, color = color, fade = fade,
      }
   end
end

function Vfx.sparks(count, x, y, speed, life)
   Vfx.particles(count, x, y, speed, speed, life, gfx.COLOR_RED, {
      gfx.COLOR_WHITE, gfx.COLOR_YELLOW, gfx.COLOR_LIGHT_GRAY, gfx.COLOR_BLUE,
   })
end

function Vfx.text(x, y, text, color)
   text = tostring(text)
   local texts = State.game.texts
   x = util.clamp(x, 2, Config.FIELD.right - 2 - View.text_width(text))
   texts[#texts + 1] = {x = x, y = y, text = text, color = color, life = TEXT_DURATION}
end

function Vfx.shake(amount)
   effect.screen_shake(0.15, amount)
end

function Vfx.stop_shake()
   effect.stop() -- the engine can only stop all of its effects, and shake is the one used
end

function Vfx.update(game)
   -- most particles are what is left of enemies and shots, so they slow with them
   local dt, text_dt = game.time_scale.enemies, game.time_scale.effects
   for _, p in ipairs(game.particles) do
      p.x += p.vx * dt
      p.y += p.vy * dt
      p.life -= dt
      if p.fade then p.color = p.fade[math.max(1, #p.fade - p.life // (10 / 60))] end
      p.dead = p.life <= 0
   end
   for _, t in ipairs(game.texts) do
      t.y -= TEXT_SPEED * text_dt
      t.life -= text_dt
      t.dead = t.life < 0
   end
end

function Vfx.draw_particles(game)
   for _, p in ipairs(game.particles) do
      local x, y = View.position(p)
      View.dot(x, y, p.color, 2)
   end
end

function Vfx.draw_texts(game)
   for _, t in ipairs(game.texts) do
      local x, y = View.position(t)
      View.text(t.text, x, y, t.color)
   end
end

return Vfx
