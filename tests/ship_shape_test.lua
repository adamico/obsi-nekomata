local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local Player = require("src.player")
local Powerup = require("src.powerup")
local H = require("tests.helper")
local equal, step = H.equal, H.step

-- Frames of the ship on the sprite sheet: rows of six, one row a shape. The
-- morph frames lead into the shape of their row.
local NORMAL, PIERCING, RAPID, BOTH = 0, 6, 12, 18
local TO_PIERCING, TO_RAPID, TO_BOTH = PIERCING + 5, RAPID + 5, BOTH + 5
local CHARGING = 1

local SHAPES = {
   {name = "normal", powerups = {}, frame = NORMAL, tip = 6, charging_tip = 5},
   {name = "piercing", powerups = {"piercing"}, frame = PIERCING, tip = 11, charging_tip = 9},
   {name = "rapid fire", powerups = {"rapid_fire"}, frame = RAPID, tip = 10, charging_tip = 9},
   {name = "both", powerups = {"piercing", "rapid_fire"}, frame = BOTH, tip = 12, charging_tip = 11},
}

local function drawn(game)
   local draws = H.record_draws(function() Player.draw(game.player) end)
   return H.matching(draws, {sprite = "ship"})[1].frame
end

-- A ship that has finished changing into `shape`.
local function game_with(shape)
   local game = H.new_game()
   H.arm(game, shape.powerups)
   step(40)
   return game
end

-- Lets powerups run out on the next step.
local function run_out(game, ...)
   for _, kind in ipairs({...}) do H.set_time_left(game, kind, 1) end
   step(1)
end

-- Steps on for `steps` and lists the frames drawn, without repeats.
local function watch(game, steps)
   local seen = {}
   for _ = 1, steps do
      step(1)
      local frame = drawn(game)
      if seen[#seen] ~= frame then seen[#seen + 1] = frame end
   end
   return table.concat(seen, " ")
end

local function frames(...)
   return table.concat({...}, " ")
end

return {
   ["each combination of rapid fire and piercing has its shape"] = function()
      for _, shape in ipairs(SHAPES) do equal(drawn(game_with(shape)), shape.frame, shape.name) end
   end,

   ["a powerup morphs the ship through the frames in between"] = function()
      local game = H.new_game()
      Powerup.apply(game, "piercing")
      equal(watch(game, 40), frames(NORMAL, TO_PIERCING, PIERCING))
      Powerup.apply(game, "rapid_fire")
      equal(watch(game, 40), frames(PIERCING, TO_BOTH, BOTH))

      game = H.new_game()
      Powerup.apply(game, "rapid_fire")
      equal(watch(game, 40), frames(NORMAL, TO_RAPID, RAPID))
      Powerup.apply(game, "piercing")
      equal(watch(game, 40), frames(RAPID, TO_BOTH, BOTH))

      game = H.new_game()
      H.arm(game, {"rapid_fire", "piercing"})
      equal(watch(game, 40), frames(NORMAL, TO_PIERCING, PIERCING, TO_BOTH, BOTH))
   end,

   ["a powerup running out morphs the ship back"] = function()
      local piercing, rapid, both = SHAPES[2], SHAPES[3], SHAPES[4]
      local game = game_with(piercing)
      run_out(game, "piercing")
      equal(watch(game, 40), frames(PIERCING, TO_PIERCING, NORMAL))

      game = game_with(rapid)
      run_out(game, "rapid_fire")
      equal(watch(game, 40), frames(RAPID, TO_RAPID, NORMAL))

      game = game_with(both)
      run_out(game, "rapid_fire")
      equal(watch(game, 40), frames(BOTH, TO_BOTH, PIERCING))

      game = game_with(both)
      run_out(game, "piercing")
      equal(watch(game, 40), frames(BOTH, TO_BOTH, RAPID))

      game = game_with(both)
      run_out(game, "piercing", "rapid_fire")
      equal(watch(game, 40), frames(BOTH, TO_BOTH, PIERCING, TO_PIERCING, NORMAL))
   end,

   ["one powerup replacing the other morphs through the normal shape"] = function()
      local game = game_with(SHAPES[2])
      run_out(game, "piercing")
      Powerup.apply(game, "rapid_fire")
      equal(watch(game, 40), frames(PIERCING, TO_PIERCING, NORMAL, TO_RAPID, RAPID))

      game = game_with(SHAPES[3])
      run_out(game, "rapid_fire")
      Powerup.apply(game, "piercing")
      equal(watch(game, 40), frames(RAPID, TO_RAPID, NORMAL, TO_PIERCING, PIERCING))
   end,

   ["each frame of a morph lasts eight steps"] = function()
      local game = H.new_game()
      Powerup.apply(game, "piercing")
      step(7)
      equal(drawn(game), NORMAL)
      step(1)
      equal(drawn(game), TO_PIERCING)
      step(7)
      equal(drawn(game), TO_PIERCING)
      step(1)
      equal(drawn(game), PIERCING)
   end,

   ["a change in the middle of a morph starts again from the last whole shape"] = function()
      local game = H.new_game()
      Powerup.apply(game, "piercing")
      step(10)
      equal(drawn(game), TO_PIERCING)
      Powerup.apply(game, "rapid_fire")
      equal(watch(game, 40), frames(NORMAL, TO_PIERCING, PIERCING, TO_BOTH, BOTH))

      game = H.new_game()
      H.arm(game, {"rapid_fire", "piercing"})
      step(20)
      equal(drawn(game), PIERCING)
      run_out(game, "rapid_fire")
      equal(watch(game, 40), frames(PIERCING))
   end,

   ["charging has a frame in every shape"] = function()
      for _, shape in ipairs(SHAPES) do
         local game = game_with(shape)
         step(30, true)
         equal(drawn(game), shape.frame + CHARGING, shape.name..", charging")
         step(41, true)
         equal(drawn(game), shape.frame + CHARGING, shape.name..", charged")
         step(1)
         equal(drawn(game), shape.frame, shape.name..", after the shot")
      end
   end,

   ["a ship that charges during a morph shows its new shape"] = function()
      local game = H.new_game()
      Powerup.apply(game, "piercing")
      step(1)
      step(9, true)
      equal(drawn(game), PIERCING + CHARGING)
      step(1)
      equal(drawn(game), TO_PIERCING)
   end,

   ["the hitbox is the same in every shape"] = function()
      for _, shape in ipairs(SHAPES) do H.assert_hitbox(game_with(shape), shape.name) end
   end,

   ["a charged shot leaves from the tip of the shape"] = function()
      for _, shape in ipairs(SHAPES) do
         local game = game_with(shape)
         step(71, true)
         step(1)
         equal(game.bullets[1].kind, "charged")
         H.near(game.bullets[1].y, Config.PLAYER.y - shape.charging_tip - 2.01, shape.name)
      end
   end,

   ["the ship keeps its shape for the next wave"] = function()
      local game = game_with(SHAPES[4])
      game.spawn_queue = {} -- the wave is cleared
      step(100)
      equal(game.player.state, "pre_entry")
      repeat step(1) until game.player.state == "moving"
      equal(drawn(game), BOTH)
   end,

   ["a new run starts in the normal shape"] = function()
      game_with(SHAPES[4])
      GamePlay.enter()
      repeat step(1) until State.game.player.state == "moving"
      equal(drawn(State.game), NORMAL)
   end,
}
