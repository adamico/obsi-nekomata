local Combat = require("src.combat")
local Powerup = require("src.powerup")
local H = require("tests.helper")
local equal, step = H.equal, H.step

-- Kills an enemy while every roll of the dice gives `roll`; returns how many
-- powerups it left.
local function drops(kind, roll)
   local game, random = H.new_game(), math.random
   local e = H.place(kind, "still")
   H.with_patched(math, {
      random = function(...)
         if select("#", ...) > 0 then return random(...) end
         return roll
      end,
   }, function() Combat.kill_enemy(game, e) end)
   return #game.powerups
end

return {
   ["is collected by touching it"] = function()
      local game = H.new_game()
      game.player.health = 1
      Powerup.spawn(game.player.x, game.player.y, "health")
      step(1)
      equal(game.player.health, 2)
      equal(game.score, 100)
      equal(#game.powerups, 0)
   end,

   ["health stops at its starting value"] = function()
      local game = H.new_game()
      equal(game.player.health, 3)
      Powerup.spawn(game.player.x, game.player.y, "health")
      step(1)
      equal(game.player.health, 3)
      equal(game.score, 100)
   end,

   ["collecting an active powerup again restarts its time"] = function()
      local durations = {rapid_fire = 300, piercing = 240, shield = 360}
      for kind, duration in pairs(durations) do
         local game = H.new_game()
         local function active() return Powerup.time_left(game, kind) > 0 end
         Powerup.apply(game, kind)
         step(100)
         Powerup.apply(game, kind)
         step(duration - 1)
         equal(active(), true, kind.." just before its time is up")
         step(1)
         equal(active(), false, kind.." after its time")
      end
   end,

   ["each enemy drops powerups at its own rate"] = function()
      local chances = {p = 0.03, P = 0.06, k = 0.08, K = 0.16, r = 0.15, R = 0.3, a = 0.15, A = 0.3, treasure = 1}
      for kind, chance in pairs(chances) do
         equal(drops(kind, chance - 0.001), 1, kind.." just inside its chance")
         if chance < 1 then equal(drops(kind, chance + 0.001), 0, kind.." just outside its chance") end
      end
   end,

   ["the shield follows the ship and runs out"] = function()
      local game = H.new_game()
      Powerup.apply(game, "shield")
      step(10)
      equal(game.shield.x, game.player.x)
      step(350)
      equal(game.shield, nil)
   end,

   ["falls off the screen when missed"] = function()
      local game = H.new_game()
      game.player.x, game.player.vx = 20, 0
      Powerup.spawn(280, 200, "health")
      step(30)
      equal(game.powerups[1].y, 170)
      step(190)
      equal(#game.powerups, 0)
   end,
}
