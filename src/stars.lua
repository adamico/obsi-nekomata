local Config = require("src.config")
local Timers = require("src.timers")
local View = require("src.view")

local Stars = {}

local SKY, SCREEN = Config.SKY, View.SCREEN
local TWINKLE, RUSH = SKY.twinkle, SKY.rush
local NORMAL_SPEED = 1

---@type table<string, integer>[] colors by the `shade` of a layer in Config.SKY, one set for each Cycle in turn
local PALETTES = {
   {dim = gfx.COLOR_INDIGO, bright = 30, white = gfx.COLOR_WHITE},
   {dim = 18, bright = 29, white = gfx.COLOR_WHITE},
   {dim = 19, bright = 31, white = gfx.COLOR_WHITE},
   {dim = 23, bright = gfx.COLOR_PEACH, white = gfx.COLOR_WHITE},
   {dim = 28, bright = 27, white = gfx.COLOR_WHITE},
}

---@class Sky
---@field distance number how far the ship has flown, in seconds at normal speed
---@field last_distance number the distance before the last step
---@field speed number times the normal one
---@field target_speed number
---@field palette integer the Cycle's place in PALETTES
---@field last_palette integer the one it fades from
---@field timers {color_fade: number}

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
   return {
      distance = 0, last_distance = 0,
      speed = NORMAL_SPEED, target_speed = NORMAL_SPEED,
      palette = 1, last_palette = 1,
      timers = {color_fade = 0},
   }
end

---@param sky Sky
function Stars.rush(sky)
   sky.target_speed = RUSH.speed
end

---@param sky Sky
function Stars.calm(sky)
   sky.target_speed = NORMAL_SPEED
end

---@param sky Sky
---@param cycle integer counted from 1
function Stars.show_cycle(sky, cycle)
   local palette = (cycle - 1) % #PALETTES + 1
   if palette == sky.palette then return end
   sky.last_palette, sky.palette = sky.palette, palette
   sky.timers.color_fade = SKY.color_fade
end

---@param layer StarLayer
---@param speed number of the sky
---@return integer pixels
local function streak_length(layer, speed)
   return math.floor((speed - NORMAL_SPEED) * layer.speed * RUSH.streak)
end

---@param sky Sky
---@param dt number
function Stars.update(sky, dt)
   Timers.update(sky, dt)
   sky.last_distance = sky.distance
   local duration = sky.target_speed > sky.speed and RUSH.build_up or RUSH.calm_down
   sky.speed = util.approach(sky.speed, sky.target_speed, (RUSH.speed - NORMAL_SPEED) * dt / duration)
   sky.distance += sky.speed * dt
end

---@param sky Sky
---@return number distance at this point between the last two steps
local function drawn_distance(sky)
   return util.lerp(sky.last_distance, sky.distance, State.step_progress)
end

---@param sky Sky
---@return number share of the last Cycle's color still showing
local function last_color_share(sky)
   return sky.timers.color_fade / SKY.color_fade
end

---Fills the screen with the dark sky behind the stars.
function Stars.draw_backdrop()
   View.clear(gfx.COLOR_BLACK)
   local bands = math.ceil(SCREEN.h / SKY.band_height)
   for i = 0, bands - 1 do
      local alpha = util.lerp(SKY.top_alpha, SKY.bottom_alpha, i / (bands - 1))
      local top = i * SKY.band_height
      local height = math.min(SKY.band_height, SCREEN.h - top)
      View.rect_fill(SCREEN.x, SCREEN.y + top, SCREEN.w, height, gfx.COLOR_DARK_BLUE, alpha)
   end
end

---@param x number
---@param y number
---@param height integer
---@param streak integer
---@param color integer
---@param alpha number
local function draw_star(x, y, height, streak, color, alpha)
   if streak > 0 then View.rect_fill(x, y - streak, 1, streak, color, alpha * RUSH.streak_alpha) end
   View.rect_fill(x, y, 1, height, color, alpha)
end

---@param sky Sky
function Stars.draw(sky)
   local distance = drawn_distance(sky)
   local old_colors, colors = PALETTES[sky.last_palette], PALETTES[sky.palette]
   local old_share = last_color_share(sky)
   for i, star in ipairs(STARS) do
      local layer = star.layer
      local wrap = SCREEN.h + layer.height + streak_length(layer, RUSH.speed)
      local y = (star.y + distance * layer.speed) % wrap - layer.height
      local streak = streak_length(layer, sky.speed)
      local alpha = layer.alpha
      if star.twinkle_speed then
         local glow = 0.5 + 0.5 * math.sin(View.time() * star.twinkle_speed + i)
         alpha *= util.lerp(TWINKLE.lowest, 1, glow)
      end
      local old_color, color = old_colors[layer.shade], colors[layer.shade]
      local x = SCREEN.x + star.x
      y += SCREEN.y
      if old_share > 0 and old_color ~= color then
         draw_star(x, y, layer.height, streak, old_color, alpha * old_share)
         alpha *= 1 - old_share
      end
      draw_star(x, y, layer.height, streak, color, alpha)
   end
end

---Fills the screen with the dark sky and its stars.
---@param sky Sky
function Stars.draw_sky(sky)
   Stars.draw_backdrop()
   Stars.draw(sky)
end

---Draws the field's border in the Cycle's color.
---@param sky Sky
function Stars.draw_border(sky)
   local old_share = last_color_share(sky)
   if old_share > 0 then View.border(PALETTES[sky.last_palette].dim) end
   View.border(PALETTES[sky.palette].dim, 1 - old_share)
end

return Stars
