local Config = require("src.config")
local Sprites = require("src.sprites")
local Timers = require("src.timers")
local View = require("src.view")

local Breakup = {}

local PIECES = Config.PIECES

---@class SpriteFlash a sprite filled with white, just before it breaks up
---@field kind string a name in Config.BREAKUPS
---@field sprite string a name in Sprites.MAP
---@field frame integer
---@field x number the centre of the hitbox
---@field y number
---@field timers {flash: number}
---@field dead boolean?

---@class Piece a part of a broken sprite
---@field kind string a name in Config.BREAKUPS
---@field sx integer top left on the sprite sheet
---@field sy integer
---@field w integer
---@field h integer
---@field x number the piece's centre
---@field y number
---@field vx number pixels per second
---@field vy number
---@field turn number radians
---@field spin number radians per second
---@field timers {life: number}
---@field dead boolean?

---@param amount number
---@return number
local function spread(amount)
   return (math.random() * 2 - 1) * amount
end

---@param broken SpriteFlash
local function cut(broken)
   local config = Config.BREAKUPS[broken.kind]
   local sx, sy, w, h = Sprites.frame(broken.sprite, broken.frame)
   local anchor_x, anchor_y = Sprites.anchor(broken.sprite)
   local pieces, parts = State.game.pieces, config.parts
   for row = 0, parts - 1 do
      local top, bottom = row * h // parts, (row + 1) * h // parts
      for column = 0, parts - 1 do
         local left, right = column * w // parts, (column + 1) * w // parts
         local center_x, center_y = (left + right) / 2, (top + bottom) / 2
         local out_x, out_y = center_x - w / 2, center_y - h / 2
         local distance = math.max(1, math.sqrt(out_x * out_x + out_y * out_y))
         local speed = config.speed * (1 + spread(PIECES.speed_spread))
         pieces[#pieces + 1] = {
            kind = broken.kind,
            sx = sx + left, sy = sy + top, w = right - left, h = bottom - top,
            x = broken.x - anchor_x + center_x, y = broken.y - anchor_y + center_y,
            vx = out_x / distance * speed + spread(PIECES.scatter),
            vy = out_y / distance * speed + spread(PIECES.scatter),
            turn = 0, spin = spread(PIECES.spin),
            timers = {life = config.duration},
         }
      end
   end
end

---Breaks a frame of a sprite into pieces, after a white flash if its kind has one.
---@param kind string a name in Config.BREAKUPS
---@param sprite string a name in Sprites.MAP
---@param frame integer counted from 0
---@param x number the centre of the hitbox
---@param y number
function Breakup.start(kind, sprite, frame, x, y)
   local broken = {kind = kind, sprite = sprite, frame = frame, x = x, y = y}
   local flash = Config.BREAKUPS[kind].flash
   if not flash then
      cut(broken)
      return
   end
   broken.timers = {flash = flash}
   local flashes = State.game.flashes
   flashes[#flashes + 1] = broken
end

---@param piece Piece
local function expire(piece)
   piece.dead = true
end

---@param broken SpriteFlash
local function end_flash(broken)
   broken.dead = true
   cut(broken)
end

---@param game table
---@param dt number seconds, not slowed by slow motion
function Breakup.update(game, dt)
   local piece_dt = game.time_scale.enemies
   for _, piece in ipairs(game.pieces) do
      piece.x += piece.vx * piece_dt
      piece.y += piece.vy * piece_dt
      piece.turn += piece.spin * piece_dt
      Timers.update(piece, piece_dt, expire)
   end
   for _, broken in ipairs(game.flashes) do Timers.update(broken, dt, end_flash) end
end

---@param game table
function Breakup.draw(game)
   for _, piece in ipairs(game.pieces) do
      local x, y = View.position(piece)
      local alpha = PIECES.alpha * piece.timers.life / Config.BREAKUPS[piece.kind].duration
      View.sprite_part(piece.sx, piece.sy, piece.w, piece.h, x, y, piece.turn, alpha)
   end
   for _, broken in ipairs(game.flashes) do
      View.sprite(broken.sprite, broken.frame, broken.x, broken.y, "silhouette", gfx.COLOR_WHITE)
   end
end

return Breakup
