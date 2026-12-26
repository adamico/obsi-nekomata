local Config = require("src.config")
local Random = require("src.random")
local Timers = require("src.timers")
local Vfx = require("src.vfx")
local View = require("src.view")

local BossDamage = {}

local STAGES, SMOKE, GLOW = Config.BOSS_STAGES, Config.BOSS_SMOKE, Config.BOSS_GLOW

---@param boss table
---@return BossStage
local function stage_of(boss)
   local share = boss.health / boss.max_health
   for _, stage in ipairs(STAGES) do
      if share >= stage.from then return stage end
   end
   return STAGES[#STAGES]
end

---@param boss table
---@param stage BossStage
local function smoke(boss, stage)
   local interval = stage.smoke_interval
   if not interval or Timers.active(boss, "smoke") then return end
   boss.timers.smoke = interval
   local color = math.random() < stage.orange_share and gfx.COLOR_ORANGE or gfx.COLOR_LIGHT_GRAY
   local x = boss.x + Random.spread(SMOKE.reach_x)
   local y = boss.y + Random.spread(SMOKE.reach_y)
   Vfx.smoke(x, y, color)
end

---@param boss table
---@param dt number seconds that pass for enemies in this step
function BossDamage.update(boss, dt)
   local stage = stage_of(boss)
   boss.pulse = (boss.pulse or 0) + stage.pulse_speed * dt
   smoke(boss, stage)
end

---@param boss table
---@return integer pixels below its place
function BossDamage.shudder(boss)
   local shudder = stage_of(boss).shudder
   if not shudder then return 0 end
   local time = boss.settled_time % shudder.period
   return time < shudder.duration and time // shudder.interval % 2 * shudder.reach or 0
end

---@param boss table
---@param x number where the Boss is drawn
---@param y number
function BossDamage.draw_glow(boss, x, y)
   local beat = 0.5 + 0.5 * math.sin(boss.pulse or 0)
   local radius = util.lerp(GLOW.first_radius, GLOW.last_radius, beat)
   View.glow(x, y, radius, gfx.COLOR_YELLOW, util.lerp(GLOW.first_alpha, GLOW.last_alpha, beat))
end

return BossDamage
