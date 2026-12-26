local Bullet = require("src.bullet")
local H = require("tests.helper")
local Player = require("src.player")
local View = require("src.view")

-- Where the ship is drawn at this point between two steps.
local function drawn_ship_x(game, progress)
   State.step_progress = progress
   local drawn
   H.with_patched(View, {
      sprite = function(_, _, x) drawn = x end,
      rect_fill = function() end,
   }, function() Player.draw(game.player) end)
   return drawn
end

local function drawn_core_radius(game, progress)
   State.step_progress = progress
   local drawn = 0
   local cores = H.matching(H.record_draws(function() Bullet.draw(game) end), {call = "circ_fill", alpha = 1})
   for _, core in ipairs(cores) do drawn = math.max(drawn, core.r) end
   return drawn
end

local Tests = {}

function Tests.a_charged_shot_pulses_between_steps()
   local game = H.new_game()
   local charged_shot = Bullet.spawn(100, 200, "charged", "player")
   H.near(drawn_core_radius(game, 0), charged_shot.size, "a charged shot")
   assert(drawn_core_radius(game, 0.5) > charged_shot.size, "it grows before the next step")
end

function Tests.the_ship_is_drawn_between_its_last_two_places()
   local game = H.new_game()
   H.step(1)
   local before = game.player.x
   H.step(1)
   local after = game.player.x
   assert(after > before, "the ship moves")
   H.near(drawn_ship_x(game, 0), before, "as the step has just run")
   H.near(drawn_ship_x(game, 0.5), (before + after) / 2, "half a step later")
   H.near(game.player.x, after, "the ship's real place")
end

function Tests.a_shot_is_drawn_between_its_last_two_places()
   local shot = Bullet.spawn(100, 200, "normal", "player")
   H.near(select(2, View.position(shot)), 200, "a new shot")
   H.step(1)
   State.step_progress = 0.5
   H.near(select(2, View.position(shot)), (200 + shot.y) / 2, "after a step")
end

function Tests.the_ship_jumps_back_to_the_centre()
   local game = H.new_game()
   game.player.x = 40
   H.step(1)
   Player.exit(game.player)
   for _ = 1, 120 do
      local before = game.player.x
      H.step(1)
      if math.abs(game.player.x - before) > 20 then
         State.step_progress = 0.5
         H.near((View.position(game.player)), 160, "no place in between")
         return
      end
   end
   error("the ship never went back to the centre")
end

return Tests
