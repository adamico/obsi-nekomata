-- Drawing on the field. Game code uses field coordinates, one unit per pixel;
-- this is the only place that knows where the field sits on the screen.
local Clock = require("src.clock")
local Config = require("src.config")
local Sprites = require("src.sprites")

local View = {}

local SCREEN, FIELD = Config.SCREEN, Config.FIELD
local LEFT, TOP = (SCREEN.width - FIELD.width) // 2, (SCREEN.height - FIELD.height) // 2
local LINE_HEIGHT = 16
local FONT_HEIGHT = 12
local BLOCK_GAP = 8 -- extra space between two blocks of lines
local FRAME_WIDTH = 2 -- just outside the field

-- The parts of the screen beside the field, in field coordinates. src/hud.lua
-- fills them.
View.LEFT_PANEL = {x = -LEFT, y = -TOP, w = LEFT, h = SCREEN.height}
View.RIGHT_PANEL = {x = FIELD.width, y = -TOP, w = LEFT, h = SCREEN.height}

local MARGINS = {
   View.LEFT_PANEL,
   View.RIGHT_PANEL,
   {x = 0, y = -TOP, w = FIELD.width, h = TOP},
   {x = 0, y = FIELD.height, w = FIELD.width, h = TOP},
}

-- Call first in every _draw: it puts field (0, 0) in place.
function View.begin()
   gfx.camera(-LEFT, -TOP)
end

---Moves what is drawn next by x, y pixels, until the next View.begin.
---@param x integer
---@param y integer
function View.offset(x, y)
   gfx.camera(-LEFT - x, -TOP - y)
end

-- Fills the whole screen, panels included.
function View.clear(color)
   gfx.clear(color)
end

-- Covers everything around the field and frames it. Draw it after the field, so
-- that whatever crosses the edge disappears behind it.
function View.margins(color, frame_color)
   for _, m in ipairs(MARGINS) do gfx.rect_fill(m.x, m.y, m.w, m.h, color) end
   local w, h = FIELD.width + 2 * FRAME_WIDTH, FIELD.height + 2 * FRAME_WIDTH
   gfx.rect_fill(-FRAME_WIDTH, -FRAME_WIDTH, w, FRAME_WIDTH, frame_color)
   gfx.rect_fill(-FRAME_WIDTH, FIELD.height, w, FRAME_WIDTH, frame_color)
   gfx.rect_fill(-FRAME_WIDTH, -FRAME_WIDTH, FRAME_WIDTH, h, frame_color)
   gfx.rect_fill(FIELD.width, -FRAME_WIDTH, FRAME_WIDTH, h, frame_color)
end

local function px(v)
   return math.floor(v)
end

-- Keeps the places of these things before a step moves them.
function View.remember(things)
   for _, thing in ipairs(things) do thing.last_x, thing.last_y = thing.x, thing.y end
end

-- For a thing that jumps to another place, so that it isn't drawn in between.
function View.forget(thing)
   thing.last_x, thing.last_y = nil, nil
end

-- Where to draw a thing now, between its places before and after the last step.
function View.position(thing)
   if not thing.last_x then return thing.x, thing.y end
   local progress = State.step_progress
   return thing.last_x + (thing.x - thing.last_x) * progress, thing.last_y + (thing.y - thing.last_y) * progress
end

-- The game's time in seconds, with the part of the next step that has passed, for
-- effects that follow from it.
function View.time()
   return State.time + State.step_progress * Clock.STEP
end

-- A square of `size` pixels, one by default.
function View.dot(x, y, color, size)
   gfx.rect_fill(px(x), px(y), size or 1, size or 1, color)
end

function View.rect_fill(x, y, w, h, color)
   gfx.rect_fill(px(x), px(y), px(w), px(h), color)
end

function View.circ(x, y, r, color)
   gfx.circ_ex(px(x), px(y), r, 2, color)
end

function View.circ_fill(x, y, r, color)
   gfx.circ_fill(px(x), px(y), r, color)
end

-- Draws a frame, counted from 0, of a sprite in src/sprites.lua over the
-- hitbox centred on x, y. `sheet` names a recolored copy of the sprite sheet in
-- images/, and `tint` a palette color to multiply it by.
function View.sprite(name, frame, x, y, sheet, tint)
   local sx, sy, w, h = Sprites.frame(name, frame)
   local anchor_x, anchor_y = Sprites.anchor(name)
   local dx, dy = px(x) - anchor_x, px(y) - anchor_y
   tint = tint or gfx.COLOR_TRUE_WHITE
   if sheet then
      gfx.img_sspr_ex(sheet, sx, sy, w, h, dx, dy, w, h, false, false, 0, tint, 1)
   else
      gfx.sspr_ex(sx, sy, w, h, dx, dy, w, h, false, false, 0, tint, 1)
   end
end

function View.image_center(name, y)
   local w, h = gfx.img_size(name)
   if not w then return end
   gfx.img_sspr(name, 0, 0, w, h, (FIELD.width - w) // 2, px(y))
end

function View.text(text, x, y, color)
   gfx.text(text, px(x), px(y), color)
end

function View.text_width(text)
   return neko.measure_text(text)
end

function View.text_center(text, y, color, scale)
   scale = scale or 1
   local w = neko.measure_text(text, scale)
   gfx.text_ex(text, (FIELD.width - w) // 2, px(y), scale, 0, color, 1, 0)
end

-- Centres a line made of {text, color} parts.
function View.parts_center(parts, y)
   local width = 0
   for _, part in ipairs(parts) do width = width + View.text_width(part[1]) end
   local x = (FIELD.width - width) / 2
   for _, part in ipairs(parts) do
      View.text(part[1], x, y, part[2])
      x += View.text_width(part[1])
   end
end

function View.lines_center(lines, y, color)
   for _, line in ipairs(lines) do
      View.text_center(line, y, color)
      y += LINE_HEIGHT
   end
end

-- Puts one or two blocks of lines in the middle of the field. Each line is a list
-- of {text, color} parts.
function View.lines_middle(first, second)
   local count = #first + (second and #second or 0)
   local height = (count - 1) * LINE_HEIGHT + FONT_HEIGHT + (second and BLOCK_GAP or 0)
   local y = (FIELD.height - height) // 2
   for _, block in ipairs({first, second or {}}) do
      for _, parts in ipairs(block) do
         View.parts_center(parts, y)
         y += LINE_HEIGHT
      end
      y += BLOCK_GAP
   end
end

-- True for the first half of every period, in seconds. Steps of 1/60 don't add up
-- exactly, so a time just short of a new period counts as in it.
function View.blink(period)
   return (State.time + 1e-6) % period < period / 2
end

return View
