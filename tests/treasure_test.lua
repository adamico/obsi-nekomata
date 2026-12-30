local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local Enemy = require("src.enemy")
local Powerup = require("src.powerup")
local H = require("tests.helper")
local equal = H.equal

local DELAY = 30 * 60

local function treasures(game)
   local found = {}
   for _, e in ipairs(game.enemies) do
      if e.kind == "treasure" then found[#found + 1] = e end
   end
   return found
end

-- Takes every shot off the field, so that nothing clears the wave.
local function step(frames)
   for _ = 1, frames do
      H.step(1)
      State.game.bullets = {}
   end
end

-- A wave whose formation has just filled up, with a ship that can't
-- die. The step that fills it is the first of the wave's time.
local function start_wave(wave)
   local game = H.start_wave(wave)
   game.player.health = math.huge
   repeat step(1) until game.formation_ready
   return game
end

local function wait_for_treasure(game)
   repeat step(1) until #treasures(game) > 0
   return treasures(game)[1]
end

---@return boolean shown whether a powerup is drawn on the field, apart from those in the side panel
local function is_powerup_shown()
   for _, kind in ipairs(Config.POWERUP_TYPES) do
      for _, call in ipairs(H.drawn({sprite = kind})) do
         if call.x < Config.FIELD.width then return true end
      end
   end
   return false
end

return {
   ["appears once, 30 seconds into a wave that isn't cleared"] = function()
      local game = start_wave(1)
      step(DELAY - 2)
      equal(#treasures(game), 0, "treasures before 30 seconds")
      step(1)
      equal(#treasures(game), 1, "treasures at 30 seconds")
      treasures(game)[1].dead = true
      step(DELAY * 2)
      equal(#treasures(game), 0, "treasures after the first one")
   end,

   ["comes back in the next wave"] = function()
      local game = start_wave(1)
      wait_for_treasure(game)
      for _, e in ipairs(game.enemies) do e.dead = true end
      step(1)
      equal(game.state, "transition")
      repeat step(1) until game.wave == 2 and game.formation_ready
      step(DELAY - 2)
      equal(#treasures(game), 0, "treasures before 30 seconds")
      step(1)
      equal(#treasures(game), 1, "treasures at 30 seconds")
   end,

   ["patrols the field's width above the formation"] = function()
      -- half the height of each sprite; wave 9 has elites in its top row
      local half_heights = {p = 8, k = 8, r = 8, a = 8, P = 10, K = 10, R = 10, A = 10, B = 32}
      for _, wave in ipairs({1, 9, 10}) do
         local game = start_wave(wave)
         local treasure = wait_for_treasure(game)
         local left, right = treasure.x, treasure.x
         for _ = 1, 600 do
            step(1)
            left, right = math.min(left, treasure.x), math.max(right, treasure.x)
            assert(treasure.y - 8 >= 0, "the treasure is cut off at the top")
            for _, e in ipairs(game.enemies) do
               if e ~= treasure then
                  local top = e.home_y - half_heights[e.kind]
                  assert(treasure.y + 8 <= top, e.kind.." overlaps the treasure in wave "..wave)
               end
            end
         end
         equal(left, 8, "leftmost place")
         equal(right, 311, "rightmost place")
      end
   end,

   ["always drops a powerup when destroyed"] = function()
      local game = start_wave(1)
      for _ = 1, 50 do
         game.timers.treasure = 1 / 60
         local treasure = wait_for_treasure(game)
         game.powerups = {}
         Bullet.spawn(treasure.x, treasure.y, "normal", "player")
         step(1)
         equal(treasure.dead, true)
         equal(#game.powerups, 1)
      end
   end,

   ["sends its powerup to the ship when its death clears the wave"] = function()
      local seen, kinds = {}, 0
      for i = 1, 60 do
         local game = H.new_game(i % 2 == 0 and 10 or 1)
         game.player.health, game.spawn_queue = 1, {}
         local treasure = Enemy.spawn("treasure", 0, 1, "center")
         Bullet.spawn(treasure.x, treasure.y, "normal", "player")
         H.step(1)
         assert(game.state ~= "combat", "the wave was not cleared")
         equal(#game.powerups, 1, "powerups on their way")
         H.step_until(function() return #game.powerups == 0 end)
         equal(game.player.state, "exiting", "ship when the powerup arrives")
         local given = {}
         if game.player.health == 2 then given[1] = "health" end
         for _, kind in ipairs({"rapid_fire", "piercing", "shield"}) do
            if Powerup.time_left(game, kind) > 0 then given[#given + 1] = kind end
         end
         equal(#given, 1, "powerups given")
         if not seen[given[1]] then kinds = kinds + 1 end
         seen[given[1]] = true
      end
      equal(kinds, 4, "kinds of powerup given")
   end,

   ["its powerup waits for the next wave with all its time, and replaces those of the last one"] = function()
      math.randomseed(1)
      local kinds = {"rapid_fire", "piercing", "shield"}
      local seen = {}
      for _ = 1, 30 do
         local game = H.new_game()
         H.arm(game, kinds)
         H.step(60)
         game.spawn_queue = {}
         local treasure = Enemy.spawn("treasure", 0, 1, "center")
         Combat.kill_enemy(game, treasure)
         local drop = assert(treasure.drop)
         H.step_until(function() return game.wave == 2 and game.player.state == "pacifist" end)
         seen[drop.kind] = true
         for _, kind in ipairs(kinds) do
            local expected = kind == drop.kind and Config.POWERUPS[kind].duration or 0
            equal(Powerup.time_left(game, kind), expected, kind.." after a drop of "..drop.kind)
         end
      end
      for _, kind in ipairs(kinds) do assert(seen[kind], kind.." never dropped") end
   end,

   ["shows the powerup it gives when it is the last one shot"] = function()
      local game = H.new_game()
      game.formation_ready, game.spawn_queue = true, {}
      game.timers.treasure = 1 / 60
      local last = H.place("p", "waiting", 60, 60)
      H.step(1)
      H.shoot(last)
      equal(game.state, "combat", "the wave with only the Treasure left")
      H.shoot(treasures(game)[1])
      equal(game.state, "transition")
      local steps_shown = 0
      H.step_until(function()
         if is_powerup_shown() then steps_shown = steps_shown + 1 end
         return game.wave == 2
      end)
      assert(steps_shown >= 20, "the powerup was on the field for "..steps_shown.." steps")
   end,

   ["other drops are gone once the wave is cleared"] = function()
      for _, last in ipairs({"p", "treasure"}) do
         local game = H.new_game()
         game.player.health = 1
         Combat.kill_enemy(game, Enemy.spawn("treasure", 0, 1, "center"))
         H.step(1) -- the treasure's death clears nothing
         game.spawn_queue = {}
         local e = Enemy.spawn(last, 0, 5, "center")
         if last == "treasure" then
            e.dead = true -- rammed: it drops nothing
         else
            Powerup.spawn(e.x, e.y, "health")
            Combat.kill_enemy(game, e)
         end
         H.step(1)
         equal(game.state, "transition")
         equal(#game.powerups, 0, "powerups left on the field")
         equal(game.player.health, 1)
         for _, kind in ipairs({"rapid_fire", "piercing", "shield"}) do
            equal(Powerup.time_left(game, kind), 0, kind.." after killing a "..last)
         end
      end
   end,
}
