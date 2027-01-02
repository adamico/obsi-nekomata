-- Drawing on the field. Game code uses field coordinates, one unit per pixel;
-- this is the only place that knows where the field sits on the screen.
local Clock = require("src.clock")
local Config = require("src.config")
local Sprites = require("src.sprites")

local View = {}

local SCREEN, FIELD, GLOW = Config.SCREEN, Config.FIELD, Config.GLOW
local LEFT, TOP = (SCREEN.width - FIELD.width) // 2, (SCREEN.height - FIELD.height) // 2
local LINE_HEIGHT = 16
View.ROW_HEIGHT = LINE_HEIGHT
local FONT_HEIGHT = 12
View.FONT_HEIGHT = FONT_HEIGHT
local BLOCK_GAP = 8 -- extra space between two blocks of lines
local TRIANGLE_HEIGHT = 7
local FRAME_WIDTH = 2 -- just outside the field

-- The parts of the screen beside the field, in field coordinates. src/hud.lua
-- fills them.
View.LEFT_PANEL = {x = -LEFT, y = -TOP, w = LEFT, h = SCREEN.height}
View.RIGHT_PANEL = {x = FIELD.width, y = -TOP, w = LEFT, h = SCREEN.height}

---@type {x: integer, y: integer, w: integer, h: integer} the whole screen, in field coordinates
View.SCREEN = {x = -LEFT, y = -TOP, w = SCREEN.width, h = SCREEN.height}

local MARGINS = {
   View.LEFT_PANEL,
   View.RIGHT_PANEL,
   {x = 0, y = -TOP, w = FIELD.width, h = TOP},
   {x = 0, y = FIELD.height, w = FIELD.width, h = TOP},
}

---@class Area: Nekomata.Rect a rectangle, in field coordinates

---@param x number on the screen, in game pixels
---@param y number
---@return number x in field coordinates
---@return number y
function View.from_screen(x, y)
   return x - LEFT, y - TOP
end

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

---Covers everything around the field. Call it after drawing the field.
---@param color integer
function View.margins(color)
   for _, m in ipairs(MARGINS) do gfx.rect_fill(m.x, m.y, m.w, m.h, color) end
end

---Draws the field's border, just outside it.
---@param color integer
---@param alpha number? from 0, invisible, to 1, the default
function View.border(color, alpha)
   local w = FIELD.width + 2 * FRAME_WIDTH
   alpha = alpha or 1
   gfx.rect_fill(-FRAME_WIDTH, -FRAME_WIDTH, w, FRAME_WIDTH, color, alpha)
   gfx.rect_fill(-FRAME_WIDTH, FIELD.height, w, FRAME_WIDTH, color, alpha)
   gfx.rect_fill(-FRAME_WIDTH, 0, FRAME_WIDTH, FIELD.height, color, alpha)
   gfx.rect_fill(FIELD.width, 0, FRAME_WIDTH, FIELD.height, color, alpha)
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

---@param reach number
---@return number offset between -reach and reach that swings with time
function View.swing(reach)
   return math.sin(View.time() * Config.BOB_SPEED) * reach
end

---@param thing table
---@param glow BobbingGlow
---@return number x
---@return number y
function View.bobbing_position(thing, glow)
   local x, y = View.position(thing)
   return x, y + View.swing(glow.bob)
end

---@param thing table
---@param glow BobbingGlow
---@param color integer
function View.bobbing_glow(thing, glow, color)
   local x, y = View.bobbing_position(thing, glow)
   View.glow(x, y, glow.radius + View.swing(glow.pulse), color, glow.alpha)
end

-- A square of `size` pixels, one by default.
---@param x number
---@param y number
---@param color integer
---@param size integer?
---@param alpha number? from 0, invisible, to 1, the default
function View.dot(x, y, color, size, alpha)
   gfx.rect_fill(px(x), px(y), size or 1, size or 1, color, alpha or 1)
end

---@param x number
---@param y number
---@param w number
---@param h number
---@param color integer
---@param alpha number? from 0, invisible, to 1, the default
function View.rect_fill(x, y, w, h, color, alpha)
   gfx.rect_fill(px(x), px(y), px(w), px(h), color, alpha or 1)
end

---@param x number
---@param y number
---@param r number
---@param color integer
---@param alpha number? from 0, invisible, to 1, the default
function View.circ(x, y, r, color, alpha)
   gfx.circ_ex(px(x), px(y), r, 2, color, alpha or 1)
end

---@param x number
---@param y number
---@param r number
---@param color integer
---@param alpha number? from 0, invisible, to 1, the default
function View.circ_fill(x, y, r, color, alpha)
   gfx.circ_fill(px(x), px(y), r, color, alpha or 1)
end

---@param x number
---@param y number
---@param r number radius of the widest circle
---@param color integer
---@param alpha number from 0, invisible, to 1
function View.glow(x, y, r, color, alpha)
   local circles = GLOW.circles
   for i = circles, 1, -1 do View.circ_fill(x, y, r * i / circles, color, alpha * GLOW.strength / circles) end
end

-- Draws a frame, counted from 0, of a sprite in src/sprites.lua over the
-- hitbox centred on x, y. `sheet` names a recolored copy of the sprite sheet in
-- images/, and `tint` a palette color to multiply it by.
---@param name string
---@param frame integer
---@param x number
---@param y number
---@param sheet string?
---@param tint integer?
---@param alpha number? from 0, invisible, to 1, the default
---@param lean integer? how many pixels to shift the part above y to the right, 0 by default
function View.sprite(name, frame, x, y, sheet, tint, alpha, lean)
   local sx, sy, w, h = Sprites.frame(name, frame)
   local anchor_x, anchor_y = Sprites.anchor(name)
   local dx, dy = px(x) - anchor_x, px(y) - anchor_y
   tint, alpha = tint or gfx.COLOR_TRUE_WHITE, alpha or 1
   local function draw_rows(first, count, shift)
      local from_y, to_x, to_y = sy + first, dx + shift, dy + first
      if sheet then
         gfx.img_sspr_ex(sheet, sx, from_y, w, count, to_x, to_y, w, count, false, false, 0, tint, alpha)
      else
         gfx.sspr_ex(sx, from_y, w, count, to_x, to_y, w, count, false, false, 0, tint, alpha)
      end
   end
   if lean and lean ~= 0 then
      draw_rows(0, anchor_y, lean)
      draw_rows(anchor_y, h - anchor_y, 0)
   else
      draw_rows(0, h, 0)
   end
end

---@param x number its middle
---@param y number
---@param is_earned boolean dark when it isn't
function View.medal(x, y, is_earned)
   View.sprite("medal", 0, x, y, not is_earned and "silhouette" or nil, not is_earned and gfx.COLOR_DARK_GRAY or nil)
end

---Draws a sprite larger, with its middle at x, y.
---@param name string
---@param frame integer
---@param x number
---@param y number
---@param scale integer
---@param alpha number? from 0, invisible, to 1, the default
function View.large_sprite(name, frame, x, y, scale, alpha)
   local sx, sy, w, h = Sprites.frame(name, frame)
   View.sprite_part(sx, sy, w, h, x, y, 0, alpha, scale)
end

---Draws a rectangle of the sprite sheet.
---@param sx integer its top left on the sheet
---@param sy integer
---@param w integer
---@param h integer
---@param x number where its centre goes
---@param y number
---@param turn number radians around its centre
---@param alpha number? from 0, invisible, to 1, the default
---@param scale integer? 1 by default
function View.sprite_part(sx, sy, w, h, x, y, turn, alpha, scale)
   local to_w, to_h = w * (scale or 1), h * (scale or 1)
   gfx.sspr_ex(
      sx, sy, w, h, px(x - to_w / 2), px(y - to_h / 2), to_w, to_h, false, false, turn, gfx.COLOR_TRUE_WHITE,
      alpha or 1
   )
end

---@param name string
---@param y number
---@param alpha number? from 0, invisible, to 1, the default
function View.image_center(name, y, alpha)
   local w, h = gfx.img_size(name)
   if not (w and h) then return end
   gfx.img_sspr(name, 0, 0, w, h, (FIELD.width - w) // 2, px(y), alpha or 1)
end

---@param text string
---@param x number
---@param y number
---@param color integer
---@param alpha number? from 0, invisible, to 1, the default
function View.text(text, x, y, color, alpha)
   gfx.text(text, px(x), px(y), color, alpha or 1)
end

function View.text_width(text)
   return neko.measure_text(text)
end

---@param text string
---@param y number
---@param color integer
---@param scale number?
---@param alpha number? from 0, invisible, to 1, the default
function View.text_center(text, y, color, scale, alpha)
   scale = scale or 1
   local w = neko.measure_text(text, scale)
   gfx.text_ex(text, (FIELD.width - w) // 2, px(y), scale, 0, color, alpha or 1, 0)
end

---Draws a text in the middle of an area.
---@param text string
---@param area Area
---@param color integer
---@param scale number?
function View.text_middle(text, area, color, scale)
   scale = scale or 1
   local x = area.x + (area.w - neko.measure_text(text, scale)) // 2
   gfx.text_ex(text, px(x), px(area.y + (area.h - FONT_HEIGHT * scale) // 2), scale, 0, color, 1, 0)
end

---@param text string
---@param area Area
---@param marked boolean? whether the arrows chose it
function View.button(text, area, marked)
   local color = marked and gfx.COLOR_RED or gfx.COLOR_WHITE
   View.rect_fill(area.x, area.y, area.w, area.h, color)
   View.rect_fill(area.x + 1, area.y + 1, area.w - 2, area.h - 2, gfx.COLOR_BLACK)
   View.text_middle(text, area, color)
end

---Draws a triangle in the middle of an area.
---@param area Area
---@param direction "up"|"down"
---@param color integer
function View.triangle(area, direction, color)
   local x, y = area.x + area.w // 2, area.y + (area.h - TRIANGLE_HEIGHT) // 2
   for row = 0, TRIANGLE_HEIGHT - 1 do
      local reach = direction == "up" and row or TRIANGLE_HEIGHT - 1 - row
      View.rect_fill(x - reach, y + row, 2 * reach + 1, 1, color)
   end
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
---@param period number seconds
---@param time number? the game's time by default
---@return boolean
function View.blink(period, time)
   return ((time or State.time) + 1e-6) % period < period / 2
end

return View
