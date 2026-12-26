-- Slow motion on big moments. `game.slow_motions` has a timer for each
-- running one, by its name in Config.SLOW_MOTIONS.
--
-- `game.time_scale` says how many seconds pass in this step for the "ship",
-- "enemies", "shots" and "effects": the whole step normally, less in slow motion.
-- Anything that moves or counts down multiplies by it, so nothing skips a frame.
local Config = require("src.config")
local Timers = require("src.timers")

local SlowMotion = {}

local GROUPS = Config.TIME_GROUPS

-- Falls in a straight line, holds, then eases back to 1.
local function scale_at(config, time)
   local progress -- from 0 at the slowest to 1 at normal speed
   if time <= config.ramp_down then
      progress = 1 - time / config.ramp_down
   else
      progress = math.max(0, 1 - (config.duration - time) / config.ramp_up) ^ 2
   end
   return config.slowest + (1 - config.slowest) * progress
end

function SlowMotion.reset(game)
   game.slow_motions = {timers = {}}
   game.time_scale = {}
   for _, group in ipairs(GROUPS) do game.time_scale[group] = 0 end -- until the first step
end

-- Takes effect from the next step on.
function SlowMotion.trigger(game, name)
   game.slow_motions.timers[name] = Config.SLOW_MOTIONS[name].duration
end

---Takes effect from the next step on, in place of any slow motion still running.
---@param game table
---@param name string a key of Config.SLOW_MOTIONS
function SlowMotion.replace(game, name)
   game.slow_motions.timers = {}
   SlowMotion.trigger(game, name)
end

-- Call first in every step. Where slow motions overlap, the slowest one counts,
-- so a new one never speeds up what another still holds back.
function SlowMotion.update(game, dt)
   local scale, running = game.time_scale, game.slow_motions
   Timers.update(running, dt)
   for _, group in ipairs(GROUPS) do scale[group] = dt end
   for name, config in pairs(Config.SLOW_MOTIONS) do
      if Timers.active(running, name) then
         local time = config.duration - running.timers[name]
         for _, group in ipairs(config.slows) do
            scale[group] = math.min(scale[group], scale_at(config, time) * dt)
         end
      end
   end
end

return SlowMotion
