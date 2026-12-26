-- The background: stars drifting down, the near ones faster and brighter.
local Config = require("src.config")
local View = require("src.view")

local Stars = {}

local COUNT = 60
local LAYERS = {
   {speed = 9, color = gfx.COLOR_DARK_GRAY},
   {speed = 18, color = gfx.COLOR_INDIGO},
   {speed = 36, color = gfx.COLOR_LIGHT_GRAY},
}

-- Positions follow from the time, so stars need no state. The odd
-- multipliers only scatter them without a visible pattern.
function Stars.draw()
   local width, height = Config.FIELD.width, Config.FIELD.height
   for i = 1, COUNT do
      local layer = LAYERS[i % #LAYERS + 1]
      View.dot(i * 197.8 % width, (i * i * 41.3 + View.time() * layer.speed) % height, layer.color)
   end
end

return Stars
