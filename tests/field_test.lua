-- The size of the field and what moves on it: 320x240,
-- one unit per pixel, x from 0 to 319 and y from 0 to 239.
local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local Difficulty = require("src.difficulty")
local Enemy = require("src.enemy")
local Powerup = require("src.powerup")
local H = require("tests.helper")
local equal, near, step = H.equal, H.near, H.step

-- The furthest distance straight above an enemy at which a shot still hits it.
local function shot_reach(enemy_kind, bullet_kind)
   for distance = 100, 0, -0.5 do
      local game = H.new_game()
      H.place(enemy_kind, "still", 160, 100)
      Bullet.spawn(160, 100 - distance, bullet_kind, "player")
      Combat.update_bullets(game)
      if game.combo > 0 or #game.bullets > 1 or game.enemies[1].stored > 0 then return distance end
   end
end

return {
   ["the formation is spread over eleven centred columns"] = function()
      H.new_game()
      local first, middle, last = Enemy.spawn("p", 0, 0, "from_top"), Enemy.spawn("p", 1, 5, "from_top"),
         Enemy.spawn("p", 4, 10, "from_top")
      equal(first.home_x, 40)
      equal(first.home_y, Config.FORMATION.y)
      equal(middle.home_x, 160)
      equal(middle.home_y, Config.FORMATION.y + 22)
      equal(last.home_x, 280)
      equal(last.home_y, Config.FORMATION.y + 4 * 22)
   end,

   ["enemies fly in faster from the sides than from the top"] = function()
      H.new_game()
      local top, left, right = Enemy.spawn("p", 2, 5, "from_top"), Enemy.spawn("p", 2, 5, "from_left"),
         Enemy.spawn("p", 2, 5, "from_right")
      equal(top.y, -10)
      equal(left.x, -10)
      equal(right.x, 330)
      step(4)
      local speeds = Config.FORMATION.fly_in_speeds
      near(top.y, -10 + speeds.from_top * 4 / 60)
      near(left.x, -10 + speeds.from_left * 4 / 60)
      near(right.x, 330 - speeds.from_right * 4 / 60)
      assert(left.x > top.y, "no faster from the side")
   end,

   ["an enemy from a random place flies in as fast as from the sides"] = function()
      H.new_game()
      local e = Enemy.spawn("p", 4, 5, "random")
      local x, y = e.x, e.y
      step(4)
      near(math.sqrt((e.x - x) ^ 2 + (e.y - y) ^ 2), Config.FORMATION.fly_in_speeds.from_left * 4 / 60)
   end,

   ["every enemy reaches its exact place in about half a second"] = function()
      for _, entry in ipairs({"from_top", "from_left", "from_right", "random"}) do
         H.new_game()
         local enemies = {}
         for row = 0, 4 do
            for col = 0, 10 do enemies[#enemies + 1] = Enemy.spawn("r", row, col, entry) end
         end
         step(33)
         for _, e in ipairs(enemies) do
            local what = entry.." to "..e.row..","..e.col
            equal(e.state, "waiting", what)
            equal(e.x, 40 + e.col * 24, what)
            equal(e.y, Config.FORMATION.y + e.row * 22, what)
         end
      end
   end,

   ["the formation sways four pixels to each side in a bit over three seconds"] = function()
      local game = H.new_game()
      local e = Enemy.spawn("r", 0, 5, "center")
      game.formation_ready = true
      e.state = "active"
      local lowest, highest = e.x, e.x
      for _ = 1, 188 do
         step(1)
         lowest, highest = math.min(lowest, e.x), math.max(highest, e.x)
      end
      near(lowest, 156)
      near(highest, 164)
      assert(math.abs(e.x - 160) < 0.2, "not back in the middle after 188 frames: "..e.x)
   end,

   ["shots leave from the ship's tip at their own speed"] = function()
      for kind, config in pairs(Config.BULLETS) do
         local game = H.new_game()
         Bullet.spawn(160, 200, kind, "player")
         step(1)
         near(game.bullets[1].y, 200 - config.speed / 60, kind)
      end
      local speed = Config.BULLETS.normal.speed / 60
      local game = H.new_game()
      step(3, true)
      step(1)
      near(game.bullets[1].y, Config.PLAYER.y - 6 - speed)

      game = H.new_game()
      H.hold_until(game, "charging")
      step(1)
      local charging_tip = H.SHIP_SHAPES[1].charging_tip
      near(game.bullets[1].y, Config.PLAYER.y - charging_tip - speed)
   end,

   ["enemy shots fall at their speed"] = function()
      local game = H.new_game()
      Bullet.spawn_enemy_shot(20, 100)
      step(10)
      near(game.bullets[1].y, 100 + Difficulty.value("bullet_speed", 1) * 10 / 60)
   end,

   ["hitboxes have their radii"] = function()
      equal(shot_reach("p", "normal"), 6 + 3)
      equal(shot_reach("P", "normal"), 8 + 3)
      equal(shot_reach("k", "normal"), 8 + 3)
      equal(shot_reach("K", "normal"), 10 + 3)
      equal(shot_reach("r", "normal"), 8 + 3)
      equal(shot_reach("R", "normal"), 10 + 3)
      equal(shot_reach("a", "normal"), 8 + 3)
      equal(shot_reach("A", "normal"), 10 + 3)
      -- the boss is a hexagon with its flat edge 28 pixels below the centre
      equal(shot_reach("B", "normal"), 28 + 3)
      equal(shot_reach("p", "charged"), 6 + 6)
      equal(shot_reach("p", "rapid_fire"), 6 + 2)
      equal(shot_reach("p", "piercing"), 6 + 2.5)
   end,

   ["the ship has a radius of five and the shield one of fourteen"] = function()
      local game = H.new_game()
      H.assert_hitbox(game, "ship")

      game = H.new_game()
      Powerup.apply(game, "shield")
      Bullet.spawn(game.player.x + 17, Config.PLAYER.y, "normal", "enemy")
      Combat.update_bullets(game)
      equal(game.shield, nil)
   end,

   ["shots are gone once they leave the field on any side"] = function()
      local game = H.new_game()
      for _, exit in ipairs({{160, 1, 0, -3}, {160, 238, 0, 3}, {1, 100, -3, 0}, {318, 100, 3, 0}}) do
         local bullet = Bullet.spawn(exit[1], exit[2], "normal", "enemy")
         bullet.vx, bullet.vy = exit[3] * 60, exit[4] * 60
      end
      step(1)
      equal(#game.bullets, 4)
      step(2)
      equal(#game.bullets, 0)
   end,

   ["the boss patrols the whole field without leaving it"] = function()
      H.new_game(10)
      local boss = Enemy.spawn("B", 0, 5, "center")
      equal(boss.x, 160)
      equal(boss.y, Config.ENEMIES.B.home_y)
      boss.state, boss.vx = "active", 60
      local lowest, highest = boss.x, boss.x
      for _ = 1, 600 do
         step(1)
         lowest, highest = math.min(lowest, boss.x), math.max(highest, boss.x)
      end
      equal(lowest, 32)
      equal(highest, 319 - 32)
   end,

   ["a chasing diver stays on the field"] = function()
      local game = H.new_game()
      local e = H.place("K", "diving", 314, 100)
      game.player.x = 314
      for _ = 1, 20 do
         game.player.x = 314
         step(1)
         assert(e.x <= 319 - 10, "off the field at "..e.x)
      end
   end,
}
