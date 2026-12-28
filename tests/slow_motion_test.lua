local Bullet = require("src.bullet")
local Config = require("src.config")
local Enemy = require("src.enemy")
local Powerup = require("src.powerup")
local SlowMotion = require("src.slow_motion")
local H = require("tests.helper")
local equal, near, step, hit_ship = H.equal, H.near, H.step, H.hit_ship

---@type number pixels in one step, without slow motion
local SHIP_SPEED, SHOT_SPEED = Config.SPEEDS.normal.speed / 60, Config.BULLETS.normal.speed / 60
local FLY_IN_SPEED = Config.FORMATION.fly_in_speeds.from_top / 60
local RISE_SPEED, FALL_SPEED = Config.POWERUP_DROP.rise_speed / 60, Config.POWERUP_DROP.fall_speed / 60

-- An enemy that takes the next shot without moving or dying.
local function target(kind)
   local e = H.place(kind or "k", "waiting", 40, 30)
   e.health = 9
   return e
end

-- One step in which a shot of this kind lands on a target.
local function land_shot(kind, enemy_kind)
   H.shoot(target(enemy_kind), kind)
end

-- Leaves the wave running, as if more enemies were on their way.
local function kill_boss()
   local boss = Enemy.spawn("B", 0, 5, "center")
   boss.health = 1
   H.shoot(boss)
end

-- Kills the only enemy with a normal shot.
local function kill_shooter()
   local e = target("p")
   e.health = 1
   H.shoot(e)
end

-- The scales a 60th of a second after a charged shot hit, played in `steps` steps.
local function scales_after(steps)
   local game = H.new_game()
   SlowMotion.trigger(game, "charged_impact")
   for _ = 1, steps do SlowMotion.update(game, 1 / 60 / steps) end
   return game.time_scale
end

return {
   ["a shorter step slows everything in proportion"] = function()
      local whole = scales_after(1)
      local half = scales_after(2)

      for _, group in ipairs({"ship", "enemies", "shots", "effects"}) do
         near(half[group], whole[group] / 2, group)
      end
   end,

   ["a charged shot slows enemies and shots but not the ship"] = function()
      local game = H.new_game()
      land_shot("charged")
      local enemy = Enemy.spawn("p", 4, 10, "from_top")
      local shot = Bullet.spawn(250, 20, "normal", "enemy")
      local ship_x = game.player.x
      step(1)
      near(enemy.y, -10 + FLY_IN_SPEED * 0.54)
      step(1)
      near(enemy.y, -10 + FLY_IN_SPEED * 0.62)
      step(12)
      near(enemy.y, -10 + FLY_IN_SPEED * 4.5125, "enemy")
      near(shot.y, 20 + SHOT_SPEED * 4.51, "shot")
      near(game.player.x, ship_x + SHIP_SPEED * 14, "ship")
      step(1)
      near(enemy.y, -10 + FLY_IN_SPEED * 5.5125, "enemy, back at full speed")
   end,

   ["a charged shot slows time on any enemy it hits, a normal one on none"] = function()
      for _, case in ipairs({{"charged", 0.62}, {"normal", 2}, {"piercing", 2}}) do
         for _, enemy_kind in ipairs({"k", "r", "a"}) do
            H.new_game()
            land_shot(case[1], enemy_kind)
            local enemy = Enemy.spawn("p", 4, 10, "from_top")
            step(2)
            near(enemy.y, -10 + FLY_IN_SPEED * case[2], case[1].." on "..enemy_kind)
         end
      end
   end,

   ["being hit slows everything"] = function()
      local game = H.new_game()
      hit_ship(game)
      local enemy = Enemy.spawn("p", 4, 10, "from_top")
      local shot = Bullet.spawn(250, 20, "normal", "enemy")
      Powerup.spawn(20, 200, "health")
      local ship_x = game.player.x
      step(10)
      near(game.player.x, ship_x + SHIP_SPEED * 4.02, "ship")
      near(enemy.y, -10 + FLY_IN_SPEED * 4.0222, "enemy")
      near(shot.y, 20 + SHOT_SPEED * 4.02, "shot")
      near(game.powerups[1].y, 200 - RISE_SPEED * 4.02, "powerup")
      step(1)
      near(game.player.x, ship_x + SHIP_SPEED * 5.02, "ship, back at full speed")
   end,

   ["a hit the shield takes slows nothing"] = function()
      local game = H.new_game()
      Powerup.apply(game, "shield")
      hit_ship(game)
      local ship_x = game.player.x
      step(1)
      near(game.player.x, ship_x + SHIP_SPEED)
   end,

   ["beating the boss slows everything"] = function()
      local game = H.new_game(10)
      kill_boss()
      local shot = Bullet.spawn(250, 20, "normal", "enemy")
      local ship_x = game.player.x
      step(30)
      near(game.player.x, ship_x + SHIP_SPEED * 7.6856, "ship")
      near(shot.y, 20 + SHOT_SPEED * 7.6856, "shot")
      step(1)
      near(game.player.x, ship_x + SHIP_SPEED * 8.6856, "ship, back at full speed")
   end,

   -- explosions last 25 frames
   ["clearing the wave slows the last explosion"] = function()
      local game = H.new_game()
      kill_shooter()
      step(26)
      equal(#game.particles, 0)

      game = H.new_game()
      game.spawn_queue = {}
      kill_shooter()
      equal(game.state, "transition")
      step(26)
      assert(#game.particles > 0, "the explosion was not slowed")
      step(6)
      equal(#game.particles, 0)
   end,

   ["a charged shot does not free the ship from a slow motion that holds it"] = function()
      local game = H.new_game()
      hit_ship(game)
      local ship_x = game.player.x
      step(1)
      land_shot("charged")
      step(8)
      near(game.player.x, ship_x + SHIP_SPEED * 4.02)
   end,

   ["a tap still turns the ship and fires"] = function()
      local moments = {
         ["charged impact"] = function() land_shot("charged") end,
         ["ship hit"] = hit_ship,
         ["boss death"] = kill_boss,
      }
      for name, trigger in pairs(moments) do
         local game = H.new_game()
         trigger(game)
         step(2)
         local dir, shots = game.player.dir, H.count_shots(game, "player")
         step(1, true)
         step(1)
         equal(game.player.dir, -dir, name..", direction")
         equal(H.count_shots(game, "player"), shots + 1, name..", shots")
         assert(game.player.vx * dir < 0, name..", the ship did not turn")
      end
   end,

   ["a shooter caught in slow motion fires late, but only once"] = function()
      local game = H.new_game()
      local e = H.place("p", "active")
      e.step = 2
      step(H.steps(Config.ENEMY.warning_duration) - 1)
      land_shot("charged") -- the shot was due on the next step
      step(1)
      equal(H.count_shots(game, "enemy"), 1)
      step(40)
      equal(H.count_shots(game, "enemy"), 1)
   end,

   ["a powerup slowed on its way up still comes down"] = function()
      local game = H.new_game()
      Powerup.spawn(20, 200, "health")
      hit_ship(game)
      step(60)
      local y = game.powerups[1].y
      step(10)
      near(game.powerups[1].y, y + FALL_SPEED * 10)
   end,

   ["a slowed shooter still shows whole frames, for longer"] = function()
      local game = H.new_game()
      local e = Enemy.spawn("p", 4, 10, "center")
      step(1)
      equal(e.state, "waiting")
      hit_ship(game)
      local opening = 0
      for _ = 1, 60 do
         local frame = Enemy.frame(e)
         equal(math.type(frame), "integer", "frame type")
         if frame == 4 then opening = opening + 1 end
         step(1)
      end
      assert(opening > 8, "the eye opened at full speed: "..opening)
   end,
}
