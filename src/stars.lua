local Config = require("src.config")
local View = require("src.view")

local Stars = {}

local SKY, SCREEN = Config.SKY, View.SCREEN
local TWINKLE = SKY.twinkle

---@type table<string, integer> by the `shade` of a layer in Config.SKY
local COLORS = {dim = gfx.COLOR_INDIGO, bright = 30, white = gfx.COLOR_WHITE}

---@class Sky
---@field distance number how far the ship has flown, in seconds at normal speed
---@field last_distance number the distance before the last step

---@class Star
---@field x number from the left edge of the screen
---@field y number how far down it is at distance 0, before it wraps around
---@field layer table one of Config.SKY.layers
---@field twinkle_speed number? in radians per second, for a star that twinkles

---@return Star[]
local function scatter()
   local stars = {}
   for index, layer in ipairs(SKY.layers) do
      for _ = 1, layer.count do
         local n = #stars + 1
         stars[n] = {
            x = (n * 197.8 + index * 31) % SCREEN.w,
            y = n * n * 41.3,
            layer = layer,
            twinkle_speed = n % TWINKLE.every == 0 and TWINKLE.speeds[n % #TWINKLE.speeds + 1] or nil,
         }
      end
   end
   return stars
end

local STARS = scatter()

---@return Sky
function Stars.new()
   return {distance = 0, last_distance = 0}
end

---@param sky Sky
---@param dt number
function Stars.update(sky, dt)
   sky.last_distance = sky.distance
   sky.distance += dt
end

---@param sky Sky
---@return number distance at this point between the last two steps
local function drawn_distance(sky)
   return sky.last_distance + (sky.distance - sky.last_distance) * State.step_progress
end

---Fills the screen with the dark sky behind the stars.
function Stars.draw_backdrop()
   View.clear(gfx.COLOR_BLACK)
   local bands = SCREEN.h // SKY.band_height
   for i = 0, bands - 1 do
      local alpha = SKY.top_alpha + (SKY.bottom_alpha - SKY.top_alpha) * i / (bands - 1)
      View.rect_fill(
         SCREEN.x, SCREEN.y + i * SKY.band_height, SCREEN.w, SKY.band_height, gfx.COLOR_DARK_BLUE, alpha
      )
   end
end

---@param sky Sky
function Stars.draw(sky)
   local distance = drawn_distance(sky)
   for i, star in ipairs(STARS) do
      local layer = star.layer
      local y = (star.y + distance * layer.speed) % (SCREEN.h + layer.height) - layer.height
      local alpha = layer.alpha
      if star.twinkle_speed then
         local glow = 0.5 + 0.5 * math.sin(View.time() * star.twinkle_speed + i)
         alpha *= TWINKLE.lowest + (1 - TWINKLE.lowest) * glow
      end
      View.rect_fill(SCREEN.x + star.x, SCREEN.y + y, 1, layer.height, COLORS[layer.shade], alpha)
   end
end

return Stars
