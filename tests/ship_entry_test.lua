local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local equal, near, step = H.equal, H.near, H.step

local ENTRY, EXIT = H.steps(Config.PLAYER.entry_duration), H.steps(Config.PLAYER.exit_duration)

---@return DrawCall? ship
---@return DrawCall[] draws everything drawn with it
local function drawn_ship()
   local draws = H.record_draws(GamePlay.draw)
   local ships = H.matching(draws, {sprite = "ship"})
   assert(#ships <= 1, "the ship is drawn once")
   return ships[1], draws
end

---@param game table
---@param state string
---@return integer steps played until the ship is in this state
local function play_until(game, state)
   return H.step_until(function() return game.player.state == state end)
end

---@param powerups string[]?
---@return table game with a full Formation and a ship that has just begun to enter
local function entering_game(powerups)
   local game = H.start_wave(1)
   H.arm(game, powerups or {})
   for _ = 1, 600 do
      step(1)
      if game.formation_ready then return game end
      assert(not drawn_ship(), "no ship before it enters")
   end
   error("the Formation never filled")
end

---@return table game with a cleared Wave and a ship that has just begun to leave
local function leaving_game()
   local game = H.new_game()
   step(40)
   game.formation_ready = true
   game.spawn_queue = {}
   play_until(game, "exiting")
   return game
end

---@param draws DrawCall[]
---@return number[] distances of the lights from the ship's centre
local function light_distances(game, draws)
   local distances = {}
   for _, call in ipairs(H.matching(draws, {call = "rect_fill", w = 2, h = 2})) do
      distances[#distances + 1] = util.vec_dist({x = call.x, y = call.y}, game.player)
   end
   return distances
end

return {
   ["the ship isn't drawn before it enters, and is solid once it has"] = function()
      local game = entering_game()
      equal(play_until(game, "pacifist"), ENTRY, "steps to enter")
      equal(drawn_ship().alpha, 1, "alpha in the pacifist state")
      equal(play_until(game, "moving"), H.steps(Config.PLAYER.pacifist_duration), "steps until the button works")
      equal(drawn_ship().alpha, 1, "alpha under control")
   end,

   ["the ship fades in while it enters"] = function()
      local game = entering_game()
      local half = ENTRY // 2
      step(half)
      local last = drawn_ship().alpha
      near(last, half / 60 / Config.PLAYER.entry_duration, "alpha halfway")
      for _ = half + 1, ENTRY - 1 do
         step(1)
         local alpha = drawn_ship().alpha
         assert(alpha > last and alpha < 1, "the ship keeps getting more solid")
         last = alpha
      end
      step(1)
      equal(game.player.state, "pacifist")
   end,

   ["the ship fades out while it leaves, then is gone"] = function()
      local game = leaving_game()
      local half = EXIT // 2
      step(half)
      near(drawn_ship().alpha, 1 - half / 60 / Config.PLAYER.exit_duration, "alpha halfway")
      equal(play_until(game, "pre_entry"), EXIT - half, "steps left")
      equal(drawn_ship(), nil, "ship after it left")
   end,

   ["the ship fades in with the shape and colours of its powerups, and out in its normal ones"] = function()
      local fades = {
         {frame = 6, start = entering_game, powerups = {"piercing"}},
         {frame = 12, start = entering_game, powerups = {"rapid_fire"}},
         {frame = 18, start = entering_game, powerups = {"piercing", "rapid_fire"}},
         {frame = 0, start = leaving_game},
      }
      for i, fade in ipairs(fades) do
         fade.start(fade.powerups)
         step(15)
         local ship = assert(drawn_ship(), "no ship")
         equal(ship.frame, fade.frame, "frame in fade "..i)
         equal(ship.image, nil, "recolored sheet in fade "..i)
         equal(ship.color, gfx.COLOR_TRUE_WHITE, "tint in fade "..i)
      end
   end,

   ["lights close in on the entering ship, and a glow surrounds it"] = function()
      local game = entering_game()
      step(5)
      local _, early = drawn_ship()
      step(20)
      local _, late = drawn_ship()
      local before, after = light_distances(game, early), light_distances(game, late)
      assert(#before > 0, "lights")
      equal(#after, #before, "lights later on")
      for i = 1, #before do assert(after[i] < before[i], "light "..i.." came closer") end

      local glows = H.matching(late, {call = "circ_fill", x = game.player.x, y = game.player.y})
      assert(#glows > 0, "glow")
      for _, glow in ipairs(glows) do assert(glow.alpha < 1, "the glow is translucent") end

      play_until(game, "pacifist")
      local _, entered = drawn_ship()
      equal(#light_distances(game, entered), 0, "lights around a ship on the field")
   end,

   ["no lights surround a leaving ship"] = function()
      local game = leaving_game()
      step(15)
      local _, draws = drawn_ship()
      equal(#light_distances(game, draws), 0, "lights")
   end,
}
