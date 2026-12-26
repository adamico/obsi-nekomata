-- How hard each wave is. The numbers behind it are in Config.DIFFICULTY.
local Config = require("src.config")
local Waves = require("src.waves")

local Difficulty = {}

-- `name` is a field of Config.DIFFICULTY. Past the last wave of the first cycle
-- the per-wave growth stops, and the slower `late_growth` one takes over.
function Difficulty.value(name, wave)
   local growth = Config.DIFFICULTY[name] or error("unknown difficulty: "..tostring(name), 2)
   local cycle = Waves.cycle(wave)
   local late_waves = math.sqrt(math.max(wave - Config.WAVES_PER_CYCLE, 0))
   local value = growth.base
      + (growth.per_wave or 0) * math.min(wave, Config.WAVES_PER_CYCLE)
      + (growth.late_growth or 0) * late_waves
      + (growth.per_cycle or 0) * cycle
   return util.clamp(value, growth.min or value, growth.max or value)
end

-- The value for the wave being played.
function Difficulty.current(name)
   return Difficulty.value(name, State.game.wave)
end

return Difficulty
