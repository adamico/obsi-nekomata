local Config = require("src.config")
local GameOver = require("src.scenes.game_over")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local SlowMotion = require("src.slow_motion")
local Title = require("src.scenes.title")

local equal = H.equal
local SCREEN = Config.SCREEN
local STEP = 1 / 60
local INDIGO, TEAL = gfx.COLOR_INDIGO, 18

---@class DrawnStar
---@field x number
---@field y number
---@field color integer
---@field alpha number
---@field streak number how far it stretches above the star
---@field colors table<integer, number> alpha by color: a star fades from one to another

---@param scene table
---@return DrawnStar[] stars from the first unbroken run of rectangles one pixel wide
local function stars_of(scene)
   local stars = {}
   for _, call in ipairs(H.record_draws(scene.draw)) do
      if call.call == "rect_fill" and call.w == 1 then
         local star = stars[#stars]
         if not star or star.x ~= call.x then
            star = {x = call.x, top = call.y, colors = {}}
            stars[#stars + 1] = star
         end
         star.y, star.color, star.alpha = call.y, call.color, call.alpha
         star.streak = star.y - star.top
         star.colors[call.color] = call.alpha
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

---@param before DrawnStar[]
---@param after DrawnStar[]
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

---@param scene table
---@return integer pixels what the fastest star falls in a tenth of a second: 6 at normal speed
local function fall_in_tenth(scene)
   local before = stars_of(scene)
   play(scene, 6)
   local fastest = 0
   for fall in pairs(falls(before, stars_of(scene))) do fastest = math.max(fastest, fall) end
   return fastest
end

---@param scene table
---@param expected integer
---@param what string
local function assert_fall(scene, expected, what)
   local fall = fall_in_tenth(scene)
   assert(math.abs(fall - expected) <= 1, what..": fell "..fall.." pixels, expected "..expected)
end

---@return table<integer, number> colors alpha of the field's border by color
local function border_colors()
   local colors = {}
   local top = {call = "rect_fill", x = -2, y = -2, w = Config.FIELD.width + 4, h = 2}
   for _, call in ipairs(H.matching(H.record_draws(GamePlay.draw), top)) do colors[call.color] = call.alpha end
   return colors
end

---@param expected integer the only color of the farthest star and the border
---@param what string
local function assert_cycle_color(expected, what)
   local star, border = stars_of(GamePlay)[1].colors, border_colors()
   H.near(star[expected] or 0, 0.45, what..", alpha of a star")
   equal(next(star, next(star)), nil, what..", other color of a star")
   H.near(border[expected] or 0, 1, what..", alpha of the border")
   equal(next(border, next(border)), nil, what..", other color of the border")
end

---@param game table
local function kill_everything(game)
   for _, e in ipairs(game.enemies) do e.dead = true end
   game.spawn_queue = {}
   play(GamePlay, 1)
end

---@param before DrawnStar[]
---@param after DrawnStar[]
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
         local fell = 0
         for fall, count in pairs(falls(stars, moved)) do fell = fell + (fall > 0 and count or 0) end
         assert(fell > #stars / 2, "the stars stand still")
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

   ["the stars rush from the start of a run until the Wave's Enemies come"] = function()
      H.new_game()
      GamePlay.enter()
      play(GamePlay, 12)
      local fall = fall_in_tenth(GamePlay)
      assert(fall > 12 and fall < 40, "the rush builds up, but fell "..fall)
      play(GamePlay, 12)
      assert_fall(GamePlay, 48, "half a second into the run")
      play(GamePlay, 84)
      equal(State.game.state, "combat")
      play(GamePlay, 24)
      fall = fall_in_tenth(GamePlay)
      assert(fall > 12 and fall < 40, "the rush calms down, but fell "..fall)
      play(GamePlay, 30)
      assert_fall(GamePlay, 6, "a second into the wave")
   end,

   ["the stars rush between Waves and during the celebration"] = function()
      for wave, state in pairs({[2] = "transition", [10] = "boss_defeated"}) do
         local game = H.new_game(wave)
         play(GamePlay, 30)
         assert_fall(GamePlay, 6, "in wave "..wave)
         kill_everything(game)
         equal(game.state, state)
         play(GamePlay, 30)
         assert_fall(GamePlay, 48, state)
      end
   end,

   ["the game over screen is calm even if the last hit cleared the Wave"] = function()
      local game = H.new_game()
      kill_everything(game)
      play(GamePlay, 30)
      GameOver.enter()
      play(GameOver, 60)
      assert_fall(GameOver, 6, "game over")
   end,

   ["stars stretch in proportion to their speed, and only in a rush"] = function()
      H.new_game()
      for _, star in ipairs(stars_of(GamePlay)) do equal(star.streak, 0, "streak of a calm star") end
      GamePlay.enter()
      play(GamePlay, 40)
      local stars = stars_of(GamePlay)
      local far, near = stars[1].streak, stars[#stars].streak
      assert(near > 10, "a near star's streak is "..near)
      assert(near >= 8 * far, "a far star's streak is "..far)
   end,

   ["no star jumps or vanishes in view while the speed changes"] = function()
      H.new_game()
      GamePlay.enter()
      local bottom = SCREEN.height - (SCREEN.height - Config.FIELD.height) / 2
      local farthest = math.ceil(8 * 60 * STEP / 2)
      local before = stars_of(GamePlay)
      for frame = 1, 400 do
         State.step_progress = frame % 2 / 2
         if frame % 2 == 0 then play(GamePlay, 1) end
         local after = stars_of(GamePlay)
         for i, star in ipairs(after) do
            local last = before[i]
            local fall = star.y - last.y
            if fall < 0 then
               assert(last.y - last.streak + farthest >= bottom, "star "..i.." vanished in view")
               assert(star.y < 0, "star "..i.." came back in view")
            else
               assert(fall <= farthest, "star "..i.." jumped "..fall.." pixels")
            end
         end
         before = after
      end
      equal(State.game.state, "combat")
   end,

   ["each Cycle has its color, and the sixth has the first one's"] = function()
      H.new_game()
      for cycle, color in ipairs({INDIGO, TEAL, 19, 23, 28, INDIGO, TEAL}) do
         State.selected_wave = (cycle - 1) * 10 + 1
         GamePlay.enter()
         play(GamePlay, 91)
         assert_cycle_color(color, "cycle "..cycle)
      end
   end,

   ["a new Cycle's color fades in over 1.5 s when its first Wave starts"] = function()
      local game = H.new_game(10)
      kill_everything(game)
      while game.state == "boss_defeated" do
         assert_cycle_color(INDIGO, "during the celebration")
         play(GamePlay, 1)
      end
      equal(game.wave, 11)
      play(GamePlay, 45)
      local star, border = stars_of(GamePlay)[1].colors, border_colors()
      H.near(star[INDIGO], 0.225, "old color of a star halfway")
      H.near(star[TEAL], 0.225, "new color of a star halfway")
      equal(border[INDIGO], 1, "old color of the border halfway")
      H.near(border[TEAL], 0.5, "new color of the border halfway")
      play(GamePlay, 46)
      assert_cycle_color(TEAL, "after the fade")
   end,

   ["the white stars keep their color and alpha while a Cycle's color fades in"] = function()
      H.new_game()
      State.selected_wave = 11
      GamePlay.enter()
      play(GamePlay, 45)
      local stars = stars_of(GamePlay)
      local colors = stars[#stars].colors
      equal(colors[gfx.COLOR_WHITE], 0.75, "alpha of a near star")
      equal(next(colors, next(colors)), nil, "another color")
   end,
}
