-- Where each sprite sits on the sheet. README.md shows the same map for the
-- artist: a sprite can be redrawn in its place without touching code.
--
-- A sprite has up to six frames per row, `step` pixels apart. It is drawn with
-- its anchor pixel on the hitbox's centre; without one, its middle goes there.
local Sprites = {}

Sprites.FRAMES_PER_ROW = 6
Sprites.CELL = 16 -- the grid the icon is picked from

local SHEET_WIDTH = 192

local function cell(x, y, size)
   return {x = x, y = y, w = size, h = size, step = size}
end

-- An enemy with six frames: open, looking right, looking left, closed, opening,
-- half open. src/enemy.lua plays them.
local function animated(x, y, size)
   local s = cell(x, y, size)
   s.animated = true
   return s
end

Sprites.MAP = {
   -- four rows of frames: normal, piercing, rapid fire, both
   ship = {x = 0, y = 0, w = 15, h = 24, step = 16, anchor_x = 7, anchor_y = 16},

   p = animated(96, 0, 16),
   k = animated(96, 16, 16),
   r = animated(96, 32, 16),
   a = animated(96, 48, 16),
   treasure = animated(96, 64, 16),

   P = animated(0, 96, 20),
   K = animated(0, 116, 20),
   R = animated(0, 136, 20),
   A = animated(0, 156, 20),

   B = cell(128, 96, 64),

   rapid_fire = cell(96, 80, 16),
   piercing = cell(112, 80, 16),
   shield = cell(128, 80, 16),
   health = cell(144, 80, 16),
   icon = cell(160, 80, 16),
   medal = cell(176, 80, 16),
}

-- The ship's frames within a row. `morph` leads into the row's shape, so the
-- normal row has none. Frames 2 to 4 are drawn on the sheet but not used.
Sprites.SHIP_FRAMES = {moving = 0, charging = 1, morph = 5}

-- How far the top of each ship frame is above the hitbox's centre, row by row.
-- Shots and the charge effect start there.
Sprites.SHIP_TIPS = {
   {6, 5, 4, 3, 2}, -- normal has no morph frame
   {11, 9, 7, 6, 5, 8},
   {10, 9, 7, 6, 5, 7},
   {12, 11, 9, 7, 6, 12},
}

function Sprites.ship_tip(frame)
   return Sprites.SHIP_TIPS[frame // Sprites.FRAMES_PER_ROW + 1][frame % Sprites.FRAMES_PER_ROW + 1]
end

-- The top left pixel of a frame, counted from 0.
function Sprites.frame(name, frame)
   local s = Sprites.MAP[name]
   return s.x + frame % Sprites.FRAMES_PER_ROW * s.step, s.y + frame // Sprites.FRAMES_PER_ROW * s.h, s.w, s.h
end

function Sprites.anchor(name)
   local s = Sprites.MAP[name]
   return s.anchor_x or s.w // 2, s.anchor_y or s.h // 2
end

-- What `icon` in _config wants: the number of a cell on the sheet, from 1.
function Sprites.icon()
   local s = Sprites.MAP.icon
   return s.y // Sprites.CELL * (SHEET_WIDTH // Sprites.CELL) + s.x // Sprites.CELL + 1
end

return Sprites
