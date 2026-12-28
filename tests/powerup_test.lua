local Combat = require("src.combat")
local Config = require("src.config")
local Powerup = require("src.powerup")
local H = require("tests.helper")
local equal, near, step = H.equal, H.near, H.step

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
      for _, kind in ipairs({"rapid_fire", "piercing", "shield"}) do
         local duration = H.steps(Config.POWERUPS[kind].duration)
         local game = H.new_game()
         local function active() return Powerup.time_left(game, kind) > 0 end
         Powerup.apply(game, kind)
         step(duration // 2)
         Powerup.apply(game, kind)
         step(duration - 1)
         equal(active(), true, kind.." just before its time is up")
         step(1)
         equal(active(), false, kind.." after its time")
      end
   end,

   ["each enemy drops powerups at its own rate"] = function()
      for kind, config in pairs(Config.ENEMIES) do
         local chance = config.drop or 0
         if chance > 0 then equal(drops(kind, chance - 0.001), 1, kind.." just inside its chance") end
         if chance < 1 then equal(drops(kind, chance + 0.001), 0, kind.." just outside its chance") end
      end
   end,

   ["the shield follows the ship and runs out"] = function()
      local game = H.new_game()
      Powerup.apply(game, "shield")
      step(10)
      equal(game.shield.x, game.player.x)
      step(H.steps(Config.POWERUPS.shield.duration) - 11)
      assert(game.shield, "gone too soon")
      step(1)
      equal(game.shield, nil)
   end,

   ["falls off the screen when missed"] = function()
      local game = H.new_game()
      game.player.x, game.player.vx = 20, 0
      Powerup.spawn(280, 200, "health")
      local drop = Config.POWERUP_DROP
      step(H.steps(drop.rise_duration))
      near(game.powerups[1].y, 200 - drop.rise_speed * drop.rise_duration)
      H.step_until(function() return #game.powerups == 0 end)
   end,
}
