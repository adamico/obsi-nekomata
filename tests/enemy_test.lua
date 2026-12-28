local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local Enemy = require("src.enemy")
local H = require("tests.helper")
local SlowMotion = require("src.slow_motion")
local equal, step, drawn = H.equal, H.step, H.drawn
local WARNING = H.steps(Config.ENEMY.warning_duration)

local function active(kind, x)
   return H.place(kind, "active", x)
end

---@param kind string
---@return DrawCall[] copies from the faintest to the strongest
---@return DrawCall solid the enemy itself
local function drawn_diver(kind)
   local copies, solid = {}, nil
   for _, call in ipairs(drawn({sprite = kind})) do
      if call.alpha < 1 then
         copies[#copies + 1] = call
      else
         equal(solid, nil, "a second solid enemy")
         solid = call
      end
   end
   table.sort(copies, function(a, b) return a.alpha < b.alpha end)
   return copies, assert(solid, "no solid enemy")
end

---@param kind string
---@param frames integer
---@return table game
---@return table e an enemy that has been diving for this many steps
local function dive(kind, frames)
   local game = H.new_game()
   local e = active(kind, 20)
   game.player.x = 160
   e.step, e.warned = 2, true
   step(1)
   equal(e.state, "diving")
   step(frames)
   return game, e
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
      H.step_until(function() return e.state ~= "entering" end)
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
      step(WARNING)
      equal(#game.bullets, 0)
      step(1)
      equal(#game.bullets, 1)
      equal(game.bullets[1].owner, "enemy")
      equal(e.step, 1)
   end,

   ["an elite shooter aims at the ship"] = function()
      local game = H.new_game()
      active("P", 60).step = 2
      step(WARNING + 1)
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
      step(H.steps(Config.ENEMIES.a.spit_delay))
      equal(e.stored, 2)
      step(1)
      equal(e.stored, 1)
      equal(#game.bullets, 1)
      step(H.steps(Config.ENEMIES.a.spit_interval))
      equal(e.stored, 0)
   end,

   ["an elite absorber spits sooner and faster"] = function()
      H.new_game()
      local normal, elite = Config.ENEMIES.a, Config.ENEMIES.A
      assert(elite.spit_delay < normal.spit_delay and elite.spit_interval < normal.spit_interval, "no faster")
      local e = active("A")
      Enemy.store_bullet(e, 3)
      step(H.steps(elite.spit_delay))
      equal(e.stored, 3)
      step(1)
      equal(e.stored, 2)
      step(H.steps(elite.spit_interval) - 1)
      equal(e.stored, 2)
      step(1)
      equal(e.stored, 1)
   end,

   ["the attack warning starts lit, and its three blinks get shorter"] = function()
      H.new_game()
      local e = active("p")
      e.step = 2
      local blinks, was_lit = {}, false
      step(1)
      while e.timers.warning > 0 do
         local lit = #drawn({sprite = "p", color = gfx.COLOR_PEACH}) == 1
         if #blinks == 0 then assert(lit, "it starts dark") end
         if lit and not was_lit then blinks[#blinks + 1] = 0 end
         if lit then blinks[#blinks] = blinks[#blinks] + 1 end
         was_lit = lit
         step(1)
      end
      equal(#blinks, 3, "blinks")
      for i = 2, #blinks do assert(blinks[i] <= blinks[i - 1], "blink "..i.." is longer") end
      assert(blinks[#blinks] < blinks[1], "the last one is no shorter than the first")
   end,

   ["a shooter jumps up when it fires, and its shot starts where it always did"] = function()
      for _, kind in ipairs({"p", "P"}) do
         local game = H.new_game()
         local e = active(kind)
         e.step = 2
         step(WARNING)
         local rest = drawn({sprite = kind})[1].y
         step(1)
         equal(#game.bullets, 1, "shots")
         equal(game.bullets[1].y, e.home_y, "where the shot starts")
         equal(drawn({sprite = kind})[1].y, rest - 2, "drawn as it fires")
         equal(e.y, e.home_y, "its real place")
         step(8)
         equal(drawn({sprite = kind})[1].y, rest, "drawn after the jump")
      end
   end,

   ["a diver leaves three fading copies behind while it dives and returns"] = function()
      for _, kind in ipairs({"k", "K"}) do
         local game, e = dive(kind, 20)
         local copies, solid = drawn_diver(kind)
         equal(#copies, 3, "copies in the dive")
         assert(copies[1].y < copies[2].y and copies[2].y < copies[3].y and copies[3].y < solid.y, "out of order")
         assert(copies[1].alpha < copies[2].alpha and copies[2].alpha < copies[3].alpha, "no fade")

         while e.state == "diving" do
            game.player.x = 160
            step(1)
         end
         step(20)
         equal(e.state, "returning")
         copies, solid = drawn_diver(kind)
         equal(#copies, 3, "copies on the way back")
         assert(copies[1].y > copies[2].y and copies[2].y > copies[3].y and copies[3].y > solid.y, "out of order")

         H.step_until(function() return e.state ~= "returning" end)
         step(20)
         equal(#drawn_diver(kind), 0, "copies back in the formation")
      end
   end,

   ["a shot goes through the copies behind a diver"] = function()
      local game, e = dive("k", 20)
      local bullet = Bullet.spawn(e.x, e.y - 20, "normal", "player")
      local health = e.health
      equal(#drawn_diver("k"), 3, "copies")
      Combat.update_bullets(game)
      equal(bullet.dead, nil, "the shot")
      equal(e.health, health, "the diver's health")
   end,

   ["slow motion doesn't pull the copies behind a diver together"] = function()
      local game = dive("k", 20)
      local copies, solid = drawn_diver("k")
      local length = solid.y - copies[1].y
      SlowMotion.trigger(game, "charged_impact")
      for _ = 1, 14 do
         step(1)
         copies, solid = drawn_diver("k")
         equal(#copies, 3, "copies")
         assert(math.abs(solid.y - copies[1].y - length) <= 1, "the trail changed its length")
      end
   end,

   ["the copies behind a diver move with it between two steps"] = function()
      dive("K", 20)
      H.with_patched(Config.DIFFICULTY.dive_speed, {base = 600, max = 600}, function()
         step(13)
         local before, solid_before = drawn_diver("K")
         State.step_progress = 0.5
         local after, solid_after = drawn_diver("K")
         assert(solid_after.y - solid_before.y >= 4, "the diver stands still")
         for i = 1, 3 do assert(after[i].y - before[i].y >= 4, "copy "..i.." stands still") end
      end)
   end,
}
