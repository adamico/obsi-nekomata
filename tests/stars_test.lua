local Config = require("src.config")
local GameOver = require("src.scenes.game_over")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local SlowMotion = require("src.slow_motion")
local Title = require("src.scenes.title")

local equal = H.equal
local SCREEN = Config.SCREEN
local STEP = 1 / 60

---@param scene table
---@return DrawCall[] stars the first unbroken run of rectangles one pixel wide
local function stars_of(scene)
   local stars = {}
   for _, call in ipairs(H.record_draws(scene.draw)) do
      if call.call == "rect_fill" and call.w == 1 then
         stars[#stars + 1] = call
      elseif #stars > 0 then
         break
      end
   end
   return stars
end

---@param scene table
---@param steps integer
local function play(scene, steps)
   for _ = 1, steps do
      State.time = State.time + STEP
      scene.update(STEP)
   end
end

---@param before DrawCall[]
---@param after DrawCall[]
---@return table<integer, integer> stars how many stars fell each number of pixels, without those that left the screen
local function falls(before, after)
   local stars = {}
   for i, star in ipairs(after) do
      local fall = star.y - before[i].y
      if fall >= 0 then stars[fall] = (stars[fall] or 0) + 1 end
   end
   return stars
end

---@param stars table<integer, integer>
---@param speed number
---@return integer count of the stars that fell this far, give or take a pixel
local function count_near(stars, speed)
   return (stars[speed - 1] or 0) + (stars[speed] or 0) + (stars[speed + 1] or 0)
end

---@param before DrawCall[]
---@param after DrawCall[]
---@param what string
local function assert_same_stars(before, after, what)
   equal(#after, #before, what..", stars")
   for i, star in ipairs(after) do
      equal(star.x, before[i].x, what..", x of star "..i)
      equal(star.y, before[i].y, what..", y of star "..i)
      equal(star.color, before[i].color, what..", color of star "..i)
   end
end

return {
   ["the same sky keeps moving from the title to the game and the game over screen"] = function()
      H.new_game()
      Title.enter()
      local stars = stars_of(Title)
      assert(#stars > 150, "too few stars")
      for _, change in ipairs({{Title, GamePlay}, {GamePlay, GameOver}, {GameOver, Title}}) do
         local scene, next_scene = change[1], change[2]
         play(scene, 60)
         local moved = stars_of(scene)
         assert(count_near(falls(stars, moved), 60) > 0, "the stars stand still")
         next_scene.enter()
         stars = stars_of(next_scene)
         assert_same_stars(moved, stars, "after a change of screen")
      end
   end,

   ["five layers fall straight down at their own speed, whatever the ship and slow motion do"] = function()
      local game = H.new_game()
      SlowMotion.trigger(game, "boss_death")
      local ship_x, before = game.player.x, stars_of(GamePlay)
      play(GamePlay, 60)
      assert(math.abs(game.player.x - ship_x) > 10, "the ship moves")
      local after = stars_of(GamePlay)
      for i, star in ipairs(after) do equal(star.x, before[i].x, "x of star "..i) end
      local stars, counted = falls(before, after), 0
      for _, speed in ipairs({5, 12, 22, 38, 60}) do
         local count = count_near(stars, speed)
         assert(count > 0, "no star falls "..speed.." pixels a second")
         counted = counted + count
      end
      local all = 0
      for _, count in pairs(stars) do all = all + count end
      equal(counted, all, "stars at one of the five speeds")
      assert(count_near(stars, 5) > count_near(stars, 60), "most stars are far away")
   end,

   ["the sky covers the screen, lighter at the bottom, with stars one pixel wide"] = function()
      H.new_game()
      GameOver.enter()
      local top_margin = (SCREEN.height - Config.FIELD.height) / 2
      local bottom, last_alpha = -top_margin, 0
      for _, rect in ipairs(H.matching(H.record_draws(GameOver.draw), {call = "rect_fill"})) do
         if rect.w == 1 then
            assert(rect.h <= 2, "a tall star")
            assert(rect.alpha < 1, "a solid star")
         else
            equal(rect.w, SCREEN.width, "width of the sky")
            equal(rect.y, bottom, "top of a band")
            assert(rect.alpha > last_alpha, "the sky gets lighter")
            bottom, last_alpha = bottom + rect.h, rect.alpha
         end
      end
      equal(bottom, SCREEN.height - top_margin, "bottom of the sky")
      H.near(last_alpha, 0.64, "alpha at the bottom")
   end,

   ["one star in ten twinkles"] = function()
      H.new_game()
      Title.enter()
      local before = stars_of(Title)
      play(Title, 30)
      local twinkling = 0
      for i, star in ipairs(stars_of(Title)) do
         if star.alpha ~= before[i].alpha then twinkling = twinkling + 1 end
      end
      equal(twinkling, #before // 10, "twinkling stars")
   end,
}
