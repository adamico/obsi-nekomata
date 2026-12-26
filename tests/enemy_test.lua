local Config = require("src.config")
local Enemy = require("src.enemy")
local H = require("tests.helper")
local equal, step = H.equal, H.step

local function active(kind, x)
   return H.place(kind, "active", x)
end

return {
   ["enters, waits for the formation, then acts"] = function()
      local game = H.new_game()
      local e = Enemy.spawn("p", 0, 5, "from_top")
      step(1)
      equal(e.state, "entering")
      step(30)
      equal(e.state, "waiting")
      game.formation_ready = true
      step(1)
      equal(e.state, "active")
   end,

   ["a shooter flies in with its eye closed, opens it, then looks around"] = function()
      H.new_game()
      local OPEN, RIGHT, LEFT, CLOSED, OPENING, HALF_OPEN = 0, 1, 2, 3, 4, 5
      local e = Enemy.spawn("p", 0, 5, "from_top")
      equal(Enemy.frame(e), CLOSED)
      step(5)
      equal(Enemy.frame(e), CLOSED)
      while e.state == "entering" do step(1) end
      local expected = {
         {OPENING, 8}, {HALF_OPEN, 8}, {OPEN, 8},
         {OPEN, 15}, {RIGHT, 15}, {OPEN, 15}, {LEFT, 15}, {OPEN, 15}, {RIGHT, 15},
      }
      for i, look in ipairs(expected) do
         for _ = 1, look[2] do
            equal(Enemy.frame(e), look[1], "look "..i)
            step(1)
         end
      end
   end,

   ["the boss has a single look"] = function()
      H.new_game(10)
      local boss = Enemy.spawn("B", 0, 5, "center")
      for _ = 1, 100 do
         equal(Enemy.frame(boss), 0)
         step(1)
      end
   end,

   ["a misspelled difficulty in the config is an error"] = function()
      H.new_game()
      H.with_patched(Config.ENEMIES.p, {health = "boss_helth"}, function()
         equal(pcall(Enemy.spawn, "p", 0, 5, "center"), false)
      end)
   end,

   ["a shooter warns before it fires"] = function()
      local game = H.new_game()
      local e = active("p")
      e.step = 2
      step(30)
      equal(#game.bullets, 0)
      step(1)
      equal(#game.bullets, 1)
      equal(game.bullets[1].owner, "enemy")
      equal(e.step, 1)
   end,

   ["an elite shooter aims at the ship"] = function()
      local game = H.new_game()
      active("P", 60).step = 2
      step(31)
      assert(game.bullets[1].vx > 0)
   end,

   ["a diver dives, then flies back"] = function()
      local game = H.new_game()
      local e = active("k", 20)
      e.step = 2
      for _, expected in ipairs({"diving", "returning", "active"}) do
         for _ = 1, 200 do
            if e.state == expected then break end
            game.player.x = 160 -- out of the diver's way
            step(1)
         end
         equal(e.state, expected)
      end
   end,

   ["an absorber spits back what it stored"] = function()
      local game = H.new_game()
      local e = active("a")
      Enemy.store_bullet(e, 2)
      step(90)
      equal(e.stored, 2)
      step(1)
      equal(e.stored, 1)
      equal(#game.bullets, 1)
      step(15)
      equal(e.stored, 0)
   end,

   ["an elite absorber spits sooner and faster"] = function()
      H.new_game()
      local e = active("A")
      Enemy.store_bullet(e, 3)
      step(60)
      equal(e.stored, 3)
      step(1)
      equal(e.stored, 2)
      step(11)
      equal(e.stored, 2)
      step(1)
      equal(e.stored, 1)
   end,
}
