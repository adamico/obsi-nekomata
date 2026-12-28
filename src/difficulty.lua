-- How hard each wave is. The numbers behind it are in Config.DIFFICULTY.
local Config = require("src.config")
local Waves = require("src.waves")

local Difficulty = {}

---@class DifficultyGrowth
---@field base number
---@field per_wave number? added for each Wave of the first Cycle
---@field late_growth number? added times the square root of the Waves after the first Cycle
---@field per_cycle number? added for each Cycle, the first one included
---@field min number?
---@field max number?

---@param growth DifficultyGrowth
---@param wave integer
---@return number
function Difficulty.scale(growth, wave)
   local cycle = Waves.cycle(wave)
   local late_waves = math.sqrt(math.max(wave - Config.WAVES_PER_CYCLE, 0))
   local value = growth.base
      + (growth.per_wave or 0) * math.min(wave, Config.WAVES_PER_CYCLE)
      + (growth.late_growth or 0) * late_waves
      + (growth.per_cycle or 0) * cycle
   return util.clamp(value, growth.min or value, growth.max or value)
end

---@param name string a key of Config.DIFFICULTY
---@param wave integer
---@return number
function Difficulty.value(name, wave)
   local growth = Config.DIFFICULTY[name] or error("unknown difficulty: "..tostring(name), 2)
   return Difficulty.scale(growth, wave)
end

-- The value for the wave being played.
function Difficulty.current(name)
   return Difficulty.value(name, State.game.wave)
end

return Difficulty
