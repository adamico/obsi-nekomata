local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local Difficulty = require("src.difficulty")
local Powerup = require("src.powerup")
local H = require("tests.helper")
local equal, step = H.equal, H.step
local COMBO = H.steps(Config.SCORE.combo_duration)

local function target(kind, x, y)
   return H.place(kind, "still", x or 160, y or 100)
end

-- Resolves a single hit without moving anything.
local function hit(game, e, kind)
   game.bullets = {}
   local bullet = Bullet.spawn(e.x, e.y, kind or "normal", "player")
   Combat.update_bullets(game)
   return bullet
end

-- A game in which a tap has just fired this many shots. They are taken off the
-- field, to be sent to their targets one by one.
local function fire_volley(shots)
   local game = H.new_game()
   H.arm(game, {"rapid_fire"})
   step(1, true)
   step(1 + (shots - 1) * H.steps(Config.POWERUPS.rapid_fire.interval))
   equal(#game.bullets, shots, "shots in the volley")
   local volley = game.bullets
   game.bullets = {}
   return game, volley
end

local function land(game, volley, shot, e)
   local bullet = volley[shot]
   bullet.x, bullet.y = e.x, e.y
   game.bullets = {bullet}
   Combat.update_bullets(game)
   equal(bullet.dead, true, "shot "..shot.." used up")
end

local function miss(game, volley, shot)
   land(game, volley, shot, {x = 20, y = -5})
end

return {
   ["a shot kills a shooter, scores and builds the combo"] = function()
      local game = H.new_game()
      local e = target("p")
      local bullet = hit(game, e)
      equal(e.dead, true)
      equal(bullet.dead, true)
      equal(game.score, Config.ENEMIES.p.score)
      equal(game.combo, 1)
   end,

   ["every enemy has its health and score"] = function()
      for kind, config in pairs(Config.ENEMIES) do
         local game = H.new_game()
         local e = target(kind)
         equal(e.health, kind == "B" and Difficulty.value("boss_health", 1) or config.health, kind)
         Combat.kill_enemy(game, e)
         equal(game.score, config.score, kind)
      end
   end,

   ["elites are tougher than normal enemies, worth more and drop more"] = function()
      for elite, normal in pairs({P = "p", K = "k", R = "r", A = "a"}) do
         for _, name in ipairs({"health", "score", "drop"}) do
            assert(Config.ENEMIES[elite][name] > Config.ENEMIES[normal][name], elite.."'s "..name)
         end
      end
   end,

   ["a miss cashes the combo in"] = function()
      local game = H.new_game()
      game.combo = 3
      Bullet.spawn(20, -5, "normal", "player")
      Combat.update_bullets(game)
      equal(game.combo, 0)
      equal(game.best_combo, 3)
      equal(game.score, 300)
   end,

   ["a combo ends and pays out some time after its last hit"] = function()
      local game = H.new_game()
      game.formation_ready = true
      hit(game, target("p"))
      hit(game, target("p"))
      local score = game.score
      game.enemies, game.bullets = {}, {}
      H.step(COMBO - 1)
      equal(game.combo, 2, "combo just before its time is up")
      H.step(1)
      equal(game.combo, 0, "combo after its time")
      equal(game.best_combo, 2)
      equal(game.score, score + 200)
   end,

   ["a hit gives the combo its full time again"] = function()
      local game = H.new_game()
      game.formation_ready = true
      hit(game, target("p"))
      game.enemies, game.bullets = {}, {}
      H.step(COMBO - 20)
      hit(game, target("p"))
      game.enemies, game.bullets = {}, {}
      H.step(COMBO - 1)
      equal(game.combo, 2, "combo just before its new time is up")
      H.step(1)
      equal(game.combo, 0)
   end,

   ["a combo started after a miss has its full time"] = function()
      local game = H.new_game()
      game.formation_ready = true
      hit(game, target("p"))
      game.enemies, game.bullets = {}, {}
      H.step(COMBO - 20)
      Bullet.spawn(20, -5, "normal", "player")
      H.step(1)
      equal(game.combo, 0, "combo after a miss")
      hit(game, target("p"))
      game.enemies, game.bullets = {}, {}
      H.step(COMBO - 1)
      equal(game.combo, 1)
   end,

   ["a volley that only misses ends the combo once, with its last shot"] = function()
      local game, volley = fire_volley(3)
      game.combo = 5
      miss(game, volley, 1)
      miss(game, volley, 2)
      equal(game.combo, 5, "combo after two misses")
      miss(game, volley, 3)
      equal(game.combo, 0, "combo after three misses")
      equal(game.score, 500)
      equal(game.best_combo, 5)
   end,

   ["a volley with one hit keeps the combo, whichever shot it is"] = function()
      for hitting = 1, 3 do
         local game, volley = fire_volley(3)
         game.combo = 5
         for shot = 1, 3 do
            if shot == hitting then land(game, volley, shot, target("p")) else miss(game, volley, shot) end
         end
         equal(game.combo, 6, "combo when shot "..hitting.." hits")
      end
   end,

   ["a volley with a shot swallowed by an absorber keeps the combo"] = function()
      local game, volley = fire_volley(3)
      game.combo = 5
      land(game, volley, 1, target("a"))
      miss(game, volley, 2)
      miss(game, volley, 3)
      equal(game.combo, 5)
   end,

   ["a piercing shot that has hit doesn't end the combo when it leaves"] = function()
      local game = H.new_game()
      game.combo = 5
      local bullet = hit(game, target("p"), "piercing")
      bullet.y = -5
      Combat.update_bullets(game)
      equal(bullet.dead, true)
      equal(game.combo, 6)
   end,

   ["every shot of a volley that lands does its damage"] = function()
      for _, powerups in ipairs({{"rapid_fire"}, {"rapid_fire", "piercing"}}) do
         for offset = -16, 8 do
            local game = H.new_game()
            H.arm(game, powerups)
            local e = H.place("K", "waiting", 160 + offset, 100)
            e.health = 9
            step(1, true)
            step(100)
            equal(9 - e.health, game.combo, #powerups.." powerups, damage at offset "..offset)
         end
      end
   end,

   ["a piercing shot hits each enemy once"] = function()
      local game = H.new_game()
      local first, behind = H.place("K", "waiting", 160, 100), H.place("K", "waiting", 160, 92)
      first.health, behind.health = 9, 9
      Bullet.spawn(160, 130, "piercing", "player")
      step(30)
      equal(first.health, 8)
      equal(behind.health, 8)
      equal(game.combo, 2)
   end,

   ["a reflector shoots back"] = function()
      local game = H.new_game()
      local e = target("r")
      hit(game, e)
      equal(e.health, 2)
      equal(game.bullets[2].owner, "enemy")
      equal(#game.bullets, 2)
   end,

   ["an elite reflector splits the shot"] = function()
      local game = H.new_game()
      hit(game, target("R"))
      local left, right = game.bullets[2], game.bullets[3]
      assert(left.x < right.x and left.vx < 0, "they don't move apart")
      equal(right.vx, -left.vx)
   end,

   ["an absorber stores three bullets and bursts on the fourth"] = function()
      local game = H.new_game()
      local e = target("a")
      for _ = 1, 3 do hit(game, e) end
      equal(e.stored, 3)
      equal(e.dead, nil)
      hit(game, e)
      equal(e.dead, true)
      equal(#game.shockwaves, 1)
   end,

   ["an elite absorber stores five bullets and shatters into eight shards"] = function()
      local game = H.new_game()
      local e = target("A")
      for _ = 1, 5 do hit(game, e) end
      equal(e.stored, 5)
      equal(e.dead, nil)
      hit(game, e)
      equal(e.dead, true)
      equal(#game.bullets, 9)
   end,

   ["shards that miss leave the combo alone"] = function()
      local game = H.new_game()
      local e = target("A")
      e.stored = 5
      hit(game, e)
      game.combo = 5
      step(120)
      equal(#game.bullets, 0, "shards left on the field")
      equal(game.combo, 5)
   end,

   ["shards don't save the combo from a missed shot"] = function()
      local game = H.new_game()
      local e = target("A")
      e.stored = 5
      hit(game, e)
      game.combo = 5
      Bullet.spawn(20, 30, "normal", "player")
      step(120)
      equal(game.combo, 0)
   end,

   ["a charged shot splashes the neighbors but not its target twice"] = function()
      local game = H.new_game()
      local e, neighbor, far = target("k", 100), target("p", 146), target("p", 147)
      e.health = 9
      hit(game, e, "charged")
      equal(e.health, 7)
      game.time_scale.effects = 1 / 60 -- no game step has set it
      for _ = 1, 10 do Combat.update_shockwaves(game) end
      equal(neighbor.dead, true)
      equal(far.dead, nil)
      equal(e.health, 7)
   end,

   ["a piercing shot goes through two enemies and stops in the third"] = function()
      local game = H.new_game()
      local bullet = hit(game, target("p"), "piercing")
      equal(bullet.dead, nil)
      for _ = 1, 2 do
         target("p")
         game.enemies[1].dead = true
         game.enemies[#game.enemies - 1].dead = true
         Combat.update_bullets(game)
      end
      equal(bullet.dead, true)
      equal(bullet.kills, 3)
   end,

   ["an enemy bullet costs one health, then the ship is briefly safe"] = function()
      local game = H.new_game()
      local p = game.player
      Bullet.spawn(p.x, p.y, "normal", "enemy")
      Combat.update_bullets(game)
      equal(p.health, 2)
      Bullet.spawn(p.x, p.y, "normal", "enemy")
      Combat.update_bullets(game)
      equal(p.health, 2)
   end,

   ["the shield takes the hit instead"] = function()
      local game = H.new_game()
      Powerup.apply(game, "shield")
      Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
      Combat.update_bullets(game)
      equal(game.player.health, 3)
      equal(game.shield, nil)
   end,

   ["the shield stops a reflected piercing shot"] = function()
      local game = H.new_game()
      Powerup.apply(game, "shield")
      local bullet = Bullet.spawn(game.player.x, game.player.y - 16, "piercing", "enemy")
      step(1)
      equal(game.shield, nil)
      equal(bullet.dead, true)
      step(20)
      equal(game.player.health, 3)
   end,

   ["the shield takes the splash of a reflected charged shot too"] = function()
      -- a direct hit, and one that lands beside the ship
      for _, offset in ipairs({0, 30}) do
         local game = H.new_game()
         game.player.x, game.player.vx = 160, 0
         Powerup.apply(game, "shield")
         Bullet.spawn(160 + offset, 205, "charged", "enemy")
         step(60)
         equal(game.shield, nil, "shield, shot "..offset.." px away")
         equal(game.player.health, 3, "health, shot "..offset.." px away")
      end
   end,

   ["without a shield, the splash of a reflected charged shot hurts the ship"] = function()
      local game = H.new_game()
      game.player.x, game.player.vx = 160, 0
      Bullet.spawn(190, 205, "charged", "enemy")
      step(60)
      equal(game.player.health, 2)
   end,

   ["a charged shot's splash spares the ship and its shield"] = function()
      local game = H.new_game()
      Powerup.apply(game, "shield")
      hit(game, target("k", game.player.x, game.player.y - 30), "charged")
      game.time_scale.effects = 1 / 60 -- no game step has set it
      for _ = 1, 10 do Combat.update_shockwaves(game) end
      equal(game.player.health, 3)
      assert(game.shield, "the splash broke the shield")
   end,

   ["a diver hurts the ship and dies"] = function()
      local game = H.new_game()
      local e = target("k", game.player.x, game.player.y)
      e.state = "diving"
      Combat.update_contacts(game)
      equal(game.player.health, 2)
      equal(e.dead, true)
   end,

   ["any enemy touching the ship hurts it"] = function()
      local game = H.new_game()
      local e = target("p", game.player.x + 11, game.player.y)
      Combat.update_contacts(game)
      equal(game.player.health, 2)
      equal(e.dead, true)
   end,

   ["the last health point ends the game"] = function()
      local game = H.new_game()
      game.player.health = 1
      Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
      H.step_until(function() return State.next_scene end)
      equal(State.next_scene, "game_over")
   end,
}
