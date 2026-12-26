local Config = require("src.config")
local Player = require("src.player")
local H = require("tests.helper")
local equal, step = H.equal, H.step

---@return DrawCall[]
local function ship_parts(game)
   return H.matching(H.record_draws(function() Player.draw(game.player) end), {sprite = "ship"})
end

---@return number pixels that the front of the ship is shifted to the right of its rear
local function lean(game)
   local parts = ship_parts(game)
   return parts[1].x - parts[#parts].x
end

---@return number how far below its usual place the ship is drawn
local function recoil(game)
   return ship_parts(game)[1].y - (Config.PLAYER.y - 16)
end

---@param game table
---@return DrawCall[] the rows of the flame, from top to bottom
local function flame(game)
   local rows = {}
   for _, call in ipairs(H.record_draws(function() Player.draw(game.player) end)) do
      if call.sprite == "ship" then break end
      rows[#rows + 1] = call
   end
   table.sort(rows, function(a, b) return a.y < b.y end)
   return rows
end

---@param game table
---@return number how far below the ship's hitbox centre the flame ends
local function flame_end(game)
   local rows = flame(game)
   return rows[#rows].y + rows[#rows].h - Config.PLAYER.y - recoil(game)
end

---@param held boolean
---@return number shortest
---@return number longest over a few flickers
local function flame_range(game, held)
   local shortest, longest = math.huge, 0
   for _ = 1, 12 do
      step(1, held)
      shortest, longest = math.min(shortest, flame_end(game)), math.max(longest, flame_end(game))
   end
   return shortest, longest
end

---@param game table
---@param hull_bottom integer lowest row of the hull in the ship's middle column, below the hitbox's centre
---@param what string
local function assert_joined(game, hull_bottom, what)
   local rows = flame(game)
   local bottom = Config.PLAYER.y + recoil(game) + hull_bottom + 1
   local parts = ship_parts(game)
   local middle = parts[#parts].x + 7
   assert(#rows > 0 and rows[1].y < bottom, what..": the flame starts inside the hull")
   for _, row in ipairs(rows) do
      assert(row.y <= bottom, what..": no gap above row "..row.y)
      assert(row.x <= middle and row.x + row.w > middle, what..": the flame is under the middle of the ship")
      bottom = math.max(bottom, row.y + row.h)
   end
   assert(bottom > Config.PLAYER.y + recoil(game) + hull_bottom + 1, what..": the flame comes out of the hull")
end

local SHAPES = {
   {name = "normal", powerups = {}, hull_bottom = 4},
   {name = "piercing", powerups = {"piercing"}, hull_bottom = 3},
   {name = "rapid fire", powerups = {"rapid_fire"}, hull_bottom = 3},
   {name = "both", powerups = {"piercing", "rapid_fire"}, hull_bottom = 3},
}

return {
   ["the ship leans towards its new direction for a moment after a tap"] = function()
      local game = H.new_game()
      step(1)
      equal(lean(game), 0, "before the tap")
      step(1, true)
      step(1)
      equal(lean(game), -1, "after the tap")
      step(5)
      equal(lean(game), -1, "0.1 s later")
      step(3)
      equal(lean(game), 0, "0.15 s later")
   end,

   ["the ship leans after a bounce"] = function()
      local game = H.new_game()
      game.player.x = 313
      step(1)
      equal(game.player.dir, -1, "direction")
      equal(lean(game), -1, "at the right edge")
      step(8)
      equal(lean(game), 0, "0.13 s later")
   end,

   ["a leaning ship is drawn whole"] = function()
      local game = H.new_game()
      step(1, true)
      step(1)
      local parts = ship_parts(game)
      local y = parts[1].y
      for _, part in ipairs(parts) do
         equal(part.y, y, "top of a part")
         y += part.h
      end
      equal(y - parts[1].y, 24, "height")
   end,

   ["the ship recoils one pixel after a tap"] = function()
      local game = H.new_game()
      step(1)
      equal(recoil(game), 0, "before the tap")
      step(1, true)
      step(1)
      equal(recoil(game), 1, "after the tap")
      step(8)
      equal(recoil(game), 0, "0.15 s later")
   end,

   ["the ship recoils three pixels after a charged release, less and less"] = function()
      local game = H.new_game()
      step(71, true)
      equal(recoil(game), 0, "before the release")
      step(1)
      equal(game.bullets[1].kind, "charged")
      equal(recoil(game), 3, "after the release")
      step(3)
      equal(recoil(game), 2, "halfway")
      step(5)
      equal(recoil(game), 0, "0.15 s later")
   end,

   ["the flame joins the hull in every shape, also during a recoil"] = function()
      for _, shape in ipairs(SHAPES) do
         local game = H.new_game()
         H.arm(game, shape.powerups)
         step(40)
         assert_joined(game, shape.hull_bottom, shape.name)
         step(71, true)
         assert_joined(game, shape.hull_bottom, shape.name..", charged")
         step(1)
         equal(recoil(game), 3, shape.name..", recoil")
         assert_joined(game, shape.hull_bottom, shape.name..", recoiling")
      end
   end,

   ["the flame is short during a hold and long and red in a burnout"] = function()
      local game = H.new_game()
      local shortest, longest = flame_range(game, false)
      assert(shortest < longest, "the flame flickers")
      equal(#H.matching(flame(game), {color = gfx.COLOR_RED}), 0, "red rows in normal flight")

      step(20, true)
      equal(game.player.state, "charging")
      local _, longest_hold = flame_range(game, true)
      assert(longest_hold < shortest, "shorter during a hold")

      step(100, true)
      equal(game.player.state, "burnout")
      local shortest_burnout = flame_range(game, true)
      assert(shortest_burnout > longest, "longer in a burnout")
      assert(#H.matching(flame(game), {color = gfx.COLOR_RED}) > 0, "red in a burnout")
   end,

   ["the flame blinks with a ship that was just hit"] = function()
      local game = H.new_game()
      game.player.timers.invincible = 1
      local hidden = 0
      for _ = 1, 16 do
         step(1)
         local draws = H.record_draws(function() Player.draw(game.player) end)
         if #H.matching(draws, {sprite = "ship"}) == 0 then
            hidden = hidden + 1
            equal(#draws, 0, "flame rows without a ship")
         end
      end
      assert(hidden > 0, "the ship blinks")
   end,

   ["the hitbox stays the same while the ship leans or recoils"] = function()
      local game = H.new_game()
      step(1, true)
      step(1)
      equal(lean(game), -1, "lean")
      H.assert_hitbox(game, "leaning")

      game = H.new_game()
      step(71, true)
      step(1)
      equal(recoil(game), 3, "recoil")
      H.assert_hitbox(game, "recoiling")
   end,

   ["shots start at the same point while the ship leans or recoils"] = function()
      local game = H.new_game()
      step(1, true)
      step(1)
      local first_y = game.bullets[1].y
      step(1, true)
      equal(lean(game), -1, "lean")
      local x = game.player.x
      step(1)
      equal(game.bullets[2].x, x, "x of a shot from a leaning ship")
      equal(game.bullets[2].y, first_y, "y of a shot from a leaning ship")

      game = H.new_game()
      step(71, true)
      step(1)
      step(1, true)
      equal(recoil(game), 3, "recoil")
      x = game.player.x
      step(1)
      equal(game.bullets[2].x, x, "x of a shot from a recoiling ship")
      equal(game.bullets[2].y, first_y, "y of a shot from a recoiling ship")
   end,
}
