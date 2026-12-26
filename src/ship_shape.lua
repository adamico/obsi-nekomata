-- The ship's shape: which powerups it shows, and the morph from one shape to the
-- next. A shape is a row of ship frames on the sprite sheet. Only the picture
-- and its tip change with it, never the hitbox.
local Config = require("src.config")
local Sprites = require("src.sprites")
local Timers = require("src.timers")

local ShipShape = {}

local FRAMES = Sprites.SHIP_FRAMES
local NORMAL, PIERCING, RAPID, BOTH = 0, 1, 2, 3
local ROUNDING = 1e-9

local function frame_of(shape, column)
   return shape * Sprites.FRAMES_PER_ROW + column
end

local normal, piercing = frame_of(NORMAL, FRAMES.moving), frame_of(PIERCING, FRAMES.moving)
local rapid, both = frame_of(RAPID, FRAMES.moving), frame_of(BOTH, FRAMES.moving)
local to_piercing, to_rapid = frame_of(PIERCING, FRAMES.morph), frame_of(RAPID, FRAMES.morph)
local to_both = frame_of(BOTH, FRAMES.morph)

-- MORPHS[from][to] lists the frames shown before the new shape itself.
local MORPHS = {
   [NORMAL] = {
      [PIERCING] = {normal, to_piercing},
      [RAPID] = {normal, to_rapid},
      [BOTH] = {normal, to_piercing, piercing, to_both},
   },
   [PIERCING] = {
      [NORMAL] = {piercing, to_piercing},
      [RAPID] = {piercing, to_piercing, normal, to_rapid},
      [BOTH] = {piercing, to_both},
   },
   [RAPID] = {
      [NORMAL] = {rapid, to_rapid},
      [PIERCING] = {rapid, to_rapid, normal, to_piercing},
      [BOTH] = {rapid, to_both},
   },
   [BOTH] = {
      [NORMAL] = {both, to_both, piercing, to_piercing},
      [PIERCING] = {both, to_both},
      [RAPID] = {both, to_both},
   },
}

local function armed_shape(p)
   local has_rapid = Timers.active(p.powerups, "rapid_fire")
   local has_piercing = Timers.active(p.powerups, "piercing")
   return has_rapid and has_piercing and BOTH or has_rapid and RAPID or has_piercing and PIERCING or NORMAL
end

-- The running morph's frames and the index of the one to show now.
local function morph_progress(p)
   local frames = MORPHS[p.morph_from][p.shape]
   -- slow motion leaves fractions on the timer
   return frames, #frames - math.ceil(p.timers.morph / Config.PLAYER.morph_frame_duration - ROUNDING) + 1
end

-- The whole shape shown last. The frames in between lead nowhere but to the
-- shapes beside them, so a morph can only start from a whole one.
local function last_whole_shape(p)
   if not Timers.active(p, "morph") then return p.shape end
   local frames, index = morph_progress(p)
   while frames[index] % Sprites.FRAMES_PER_ROW == FRAMES.morph do
      index -= 1
   end
   return frames[index] // Sprites.FRAMES_PER_ROW
end

function ShipShape.reset(p)
   p.shape, p.morph_from = NORMAL, NORMAL
end

-- Starts a morph when the powerups have changed. Call it before the ship's
-- timers run: they play the morph.
function ShipShape.update(p)
   local shape = armed_shape(p)
   if shape == p.shape then return end
   p.morph_from = last_whole_shape(p)
   p.shape = shape
   local frames = MORPHS[p.morph_from][shape]
   p.timers.morph = frames and #frames * Config.PLAYER.morph_frame_duration or 0
end

-- The frame of a ship that isn't charging.
function ShipShape.moving_frame(p)
   if not Timers.active(p, "morph") then return frame_of(p.shape, FRAMES.moving) end
   local frames, index = morph_progress(p)
   return frames[index]
end

-- Morphs have no charging frame of their own, so the new shape shows at once.
function ShipShape.charging_frame(p)
   return frame_of(p.shape, FRAMES.charging)
end

return ShipShape
