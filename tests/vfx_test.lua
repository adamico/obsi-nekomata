local Config = require("src.config")
local GameOver = require("src.scenes.game_over")
local GamePlay = require("src.scenes.game_play")
local Player = require("src.player")
local Powerup = require("src.powerup")
local Vfx = require("src.vfx")
local View = require("src.view")
local H = require("tests.helper")
local equal, step = H.equal, H.step

local SHAKE_FRAMES = 9
local SHIELD_RADIUS = 14

---@class DrawnRect
---@field x number on the screen
---@field y number on the screen
---@field w number
---@field h number

---@param draw function
---@return DrawnRect[] rects in drawing order
---@return {x: number, y: number}[] texts in drawing order, on the screen
local function record_drawing(draw)
   local rects, texts, camera_x, camera_y = {}, {}, 0, 0
   local function text(_, x, y) texts[#texts + 1] = {x = x - camera_x, y = y - camera_y} end
   local function nothing() end
   H.with_patched(gfx, {
      camera = function(x, y) camera_x, camera_y = x or 0, y or 0 end,
      rect_fill = function(x, y, w, h) rects[#rects + 1] = {x = x - camera_x, y = y - camera_y, w = w, h = h} end,
      text = text, text_ex = text, clear = nothing, circ_ex = nothing, circ_fill = nothing,
      sspr_ex = nothing, img_sspr_ex = nothing,
   }, function()
      View.begin()
      draw()
   end)
   return rects, texts
end

---@param a {x: number, y: number}
---@param b {x: number, y: number}
---@param what string
local function assert_same_place(a, b, what)
   equal(a.x, b.x, what.." x")
   equal(a.y, b.y, what.." y")
end

---@param game table
---@param x integer
---@param y integer
local function set_shake(game, x, y)
   Vfx.shake(8)
   game.shake.x, game.shake.y = x, y
end

---@param p table
---@return number top of the first bar drawn
local function heat_bar_top(p)
   local top
   H.with_patched(View, {
      rect_fill = function(_, y) top = top or y end,
      circ_fill = function() end,
      dot = function() end,
   }, function() Player.draw_fx(p) end)
   return top
end

return {
   ["a shake moves the field and nothing around it"] = function()
      local game = H.new_game()
      game.state = "transition"
      game.wave_bonus, game.bonus_mult = 0, 1
      local still_rects, still_texts = record_drawing(GamePlay.draw)
      set_shake(game, 5, -3)
      local rects, texts = record_drawing(GamePlay.draw)

      equal(#rects, #still_rects, "rectangles")
      equal(#texts, #still_texts, "texts")
      local moved = 0
      for i, rect in ipairs(rects) do
         local still = still_rects[i]
         if rect.x ~= still.x or rect.y ~= still.y then
            moved = moved + 1
            equal(rect.w, 1, "width of what moved")
            assert_same_place(rect, {x = still.x + 5, y = still.y - 3}, "a star")
         end
      end
      assert(moved > 0, "the field stayed still")
      assert_same_place(rects[1], still_rects[1], "the field's background")
      for i, text in ipairs(texts) do assert_same_place(text, still_texts[i], "text "..i) end
   end,

   ["a shake fades out in 0.15 seconds"] = function()
      local game = H.new_game()
      Vfx.shake(100)
      for frame = 1, SHAKE_FRAMES - 1 do
         step(1)
         local reach = 100 * (1 - frame / SHAKE_FRAMES) + 0.5
         assert(math.abs(game.shake.x) <= reach and math.abs(game.shake.y) <= reach, "too far in frame "..frame)
      end
      step(1)
      equal(game.shake, nil)
   end,

   ["slow motion doesn't make a shake longer"] = function()
      local game = H.new_game()
      game.time_scale = {ship = 0, enemies = 0, shots = 0, effects = 0}
      Vfx.shake(8)
      for _ = 1, SHAKE_FRAMES do Vfx.update(game, 1 / 60) end
      equal(game.shake, nil)
   end,

   ["a new shake replaces the one before"] = function()
      local game = H.new_game()
      Vfx.shake(15)
      step(SHAKE_FRAMES - 1)
      Vfx.shake(2)
      equal(game.shake.strength, 2)
      step(SHAKE_FRAMES - 1)
      assert(game.shake, "it ended with the first one")
   end,

   ["the game over screen doesn't shake"] = function()
      local game = H.new_game()
      GameOver.enter()
      local _, still = record_drawing(GameOver.draw)
      set_shake(game, 5, -3)
      local _, texts = record_drawing(GameOver.draw)
      equal(#texts, #still, "texts")
      for i, text in ipairs(texts) do assert_same_place(text, still[i], "text "..i) end
   end,

   ["the whole shield shows, with the heat bar above it"] = function()
      for _, powerups in ipairs({{}, {"piercing"}, {"rapid_fire"}, {"piercing", "rapid_fire"}}) do
         local game = H.new_game()
         H.arm(game, powerups)
         Powerup.apply(game, "shield")
         local p = game.player
         p.heat = 50
         assert(p.y + SHIELD_RADIUS <= Config.FIELD.bottom, "the shield is cut off")
         equal(heat_bar_top(p), p.y - 18, "top of the heat bar")
      end
   end,
}
