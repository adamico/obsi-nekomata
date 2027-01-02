local AchievementRules = require("src.achievement_rules")
local Audio = require("src.audio")
local Config = require("src.config")
local Timers = require("src.timers")
local Vfx = require("src.vfx")

local Score = {}

local POINTS = Config.SCORE
local COMBO_DISPLAY_DURATION = 1.5
local MULTI_KILL_Y = Config.FIELD.bottom - 74

function Score.hit(game, x, y)
   game.combo += 1
   AchievementRules.combo(game)
   game.timers.combo = POINTS.combo_duration
   Vfx.text(x, y, "x"..game.combo, gfx.COLOR_YELLOW)
   Audio.play("combo_hit", x, game.combo)
end

-- A missed shot, too long without a hit, or the end of the wave cashes the combo in.
function Score.break_combo(game)
   if game.combo > 1 then
      local record = game.combo > game.best_combo
      if record then
         game.best_combo = game.combo
         Audio.play("best_combo")
      end
      local bonus = (record and POINTS.record_payout or POINTS.combo_payout) * game.combo
      game.score += bonus
      game.last_combo = {
         count = game.combo, bonus = bonus, record = record, timers = {display = COMBO_DISPLAY_DURATION},
      }
   end
   game.combo = 0
   game.timers.combo = 0
end

-- The ship is gone: a combo still running counts as the best one, but pays nothing.
function Score.end_run(game)
   if game.combo > 1 then game.best_combo = math.max(game.best_combo, game.combo) end
end

function Score.multi_kill(game, kills, x)
   if kills < 2 then return end
   game.score += kills * POINTS.multi_kill
   Vfx.text(x, MULTI_KILL_Y, "multi x"..kills, gfx.COLOR_GREEN)
   Audio.play("multi_kill", x)
end

function Score.reward(game, x, y, points)
   game.score += points
   Vfx.sparks(5, x, y, 120, 25 / 60)
end

-- Faster clears and later waves pay more. Returns the bonus and its multiplier.
function Score.wave_bonus(wave, seconds)
   local bonus, mult = POINTS.wave_bonus, 1
   for _, tier in ipairs(bonus.tiers) do
      if seconds < tier.base + tier.per_wave * wave then
         mult = tier.mult
         break
      end
   end
   return math.max(bonus.seconds - math.floor(seconds), 0) * wave * mult, mult
end

function Score.update(game, dt)
   if game.last_combo then
      Timers.update(game.last_combo, dt, function() game.last_combo = nil end)
   end
end

return Score
