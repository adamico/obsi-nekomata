local Config = require("src.config")
local Difficulty = require("src.difficulty")
local Vfx = require("src.vfx")
local View = require("src.view")

local Bullet = {}

local TRAIL_FADE = Config.TRAIL_FADE

-- The shots of one tap share a volley, and only end the combo when all of them
-- have missed.
function Bullet.new_volley()
   return {fired = 0, missed = 0}
end

-- `owner` is "player" or "enemy"; bullets never hit their own side. A bullet
-- without a `volley` gets one of its own. Take the volley away, and the bullet can
-- miss without ending the combo.
function Bullet.spawn(x, y, kind, owner, volley)
   local config = Config.BULLETS[kind]
   local bullet = {
      x = x, y = y,
      vx = 0, vy = owner == "player" and -config.speed or config.speed,
      kind = kind,
      owner = owner,
      size = config.size,
      damage = config.damage,
      pierce = config.pierce,
      splash_radius = config.splash_radius,
      volley = volley or Bullet.new_volley(),
      hit = {}, -- the enemies it has hit
      kills = 0,
   }
   bullet.volley.fired += 1
   local bullets = State.game.bullets
   bullets[#bullets + 1] = bullet
   return bullet
end

function Bullet.spawn_enemy_shot(x, y)
   local bullet = Bullet.spawn(x, y, "normal", "enemy")
   bullet.vy = Difficulty.current("bullet_speed")
   return bullet
end

function Bullet.move(game)
   local dt = game.time_scale.shots
   for _, b in ipairs(game.bullets) do
      b.x += b.vx * dt
      b.y += b.vy * dt
      if Config.BULLETS[b.kind].pierce > 0 then Vfx.sparks(2, b.x, b.y + 6, 0, math.random(10, 19) / 60) end
   end
end

---@param b table
local function draw_halo(b)
   local x, y = View.position(b)
   local glow = Config.SHOT_GLOWS[b.kind]
   local enemy_color = b.kind == "charged" and gfx.COLOR_ORANGE or gfx.COLOR_RED
   View.glow(x, y, glow.radius, b.owner == "player" and gfx.COLOR_BLUE or enemy_color, glow.alpha)
end

---@param b table
local function draw_trail(b)
   local x, y = View.position(b)
   local trail = Config.SHOT_TRAILS[b.kind]
   for i = trail.circles, 1, -1 do
      local age = i * trail.interval
      local r = b.size * (1 - i / (trail.circles + TRAIL_FADE.radius_steps))
      local alpha = TRAIL_FADE.alpha * (1 - i / (trail.circles + TRAIL_FADE.alpha_steps))
      View.circ_fill(x - b.vx * age, y - b.vy * age, r, gfx.COLOR_BLUE, alpha)
   end
end

---Draws the halos and trails of the shots. Call it before drawing what they could cover.
---@param game table
function Bullet.draw_light(game)
   for _, b in ipairs(game.bullets) do
      if b.owner == "player" then draw_trail(b) end
      draw_halo(b)
   end
end

---Draws the solid cores of the shots.
---@param game table
function Bullet.draw(game)
   for _, b in ipairs(game.bullets) do
      local x, y = View.position(b)
      local friendly = b.owner == "player"
      if b.kind == "charged" then
         local pulse = math.sin(View.time() * 6 * 2 * math.pi) * 0.5
         View.circ_fill(x, y, b.size + pulse, friendly and gfx.COLOR_BLUE or gfx.COLOR_ORANGE)
         View.circ_fill(x, y, 3, friendly and gfx.COLOR_WHITE or gfx.COLOR_RED)
      else
         View.circ_fill(x, y, b.size, friendly and gfx.COLOR_WHITE or gfx.COLOR_RED)
      end
   end
end

return Bullet
