local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local equal, step = H.equal, H.step

local DESTRUCTION_STEPS = 83 -- a second, of which slow motion stretches the first part

---@return table game
---@return table boss one hit away from its death, alone on the field
local function start_fight()
   local game = H.new_game(10)
   game.spawn_queue, game.formation_ready = {}, true
   local boss = H.place("B", "waiting", 160, 64)
   boss.health = 1
   return game, boss
end

---@param e table
local function shoot(e)
   Bullet.spawn(e.x, e.y, "normal", "player")
   step(1)
end

---@return DrawCall[] draws of any part of the Boss, without the field's shake
local function boss_draws()
   State.game.shake = nil
   return H.matching(H.record_draws(GamePlay.draw), {sprite = "B"})
end

---@return boolean
local function message_shown()
   return #H.matching(H.record_draws(GamePlay.draw), {text = "Boss defeated!"}) > 0
end

return {
   ["the beaten Boss stays in place for a second of small explosions, then breaks into 64 pieces"] = function()
      local _, boss = start_fight()
      shoot(boss)
      local explosions = 0
      for i = 1, DESTRUCTION_STEPS - 1 do
         local draws = boss_draws()
         equal(#draws, 1, "sprites in step "..i)
         equal(draws[1].x, 128, "x in step "..i)
         equal(draws[1].y, 32, "y in step "..i)
         assert(draws[1].alpha < 1, "the wreck looks solid")
         explosions = math.max(explosions, #State.game.bursts)
         step(1)
      end
      assert(explosions > 1, "no explosions")
      step(1)
      equal(#boss_draws(), 64, "pieces")
      step(65)
      equal(#boss_draws(), 64, "pieces before their time is up")
      step(1)
      equal(#boss_draws(), 0, "pieces left")
      step(60)
      equal(#State.game.bursts, 0, "bursts left")
   end,

   ["the score, its bonuses and the shockwave come at the kill, and the message after the burst"] = function()
      local game, boss = start_fight()
      game.wave_time, game.combo = 20.5, 4
      shoot(boss)
      equal(#game.shockwaves, 1, "shockwaves")
      equal(#game.enemies, 0, "enemies")
      equal(game.score, 800 + 500 + 5400, "the Boss, a record combo of 5 and the time bonus")
      for i = 1, DESTRUCTION_STEPS - 1 do
         assert(not message_shown(), "message in step "..i)
         step(1)
      end
      step(1)
      equal(message_shown(), true, "message after the burst")
      equal(game.state, "boss_defeated")
      equal(game.score, 6700, "score after the burst")
      equal(game.wave_time, 20.5, "time of the wave")
   end,

   ["once nothing is left to fight, the ship leaves and no shot can spoil the victory"] = function()
      local game, boss = start_fight()
      game.player.health = 1
      Bullet.spawn(game.player.x, game.player.y - 40, "normal", "enemy")
      shoot(boss)
      equal(#game.bullets, 0, "shots")
      equal(game.player.state, "exiting")
      step(DESTRUCTION_STEPS)
      equal(State.next_scene, nil)
   end,

   ["the shockwave of the Boss still kills its minions at once"] = function()
      local game, boss = start_fight()
      local minion = H.place("p", "waiting", 160, 130)
      shoot(boss)
      while game.wreck and not minion.dead do step(1) end
      equal(minion.dead, true)
      assert(game.wreck, "it waited for the burst")
      assert(not message_shown(), "message before the burst")
   end,

   ["the fight goes on with the minions, and the message comes when they are gone too"] = function()
      local game, boss = start_fight()
      local minion = H.place("p", "waiting", 20, 200)
      shoot(boss)
      local time = game.wave_time
      step(DESTRUCTION_STEPS - 10)
      assert(game.wave_time > time, "the fight stopped")
      equal(game.player.state, "moving")
      step(30)
      equal(game.wreck, nil, "wreck")
      equal(game.state, "combat")
      assert(not message_shown(), "message with a minion left")
      shoot(minion)
      equal(message_shown(), true, "message after the last minion")
   end,

   ["a minion killed during the destruction doesn't bring the message forward"] = function()
      local game, boss = start_fight()
      local minion = H.place("p", "waiting", 20, 200)
      shoot(boss)
      step(20)
      shoot(minion)
      equal(#game.enemies, 0, "enemies")
      assert(not message_shown(), "message before the burst")
      step(DESTRUCTION_STEPS - 21)
      equal(message_shown(), true, "message after the burst")
   end,

   ["a ship that dies during the destruction loses the run"] = function()
      local game, boss = start_fight()
      H.place("p", "waiting", 20, 100)
      game.player.health = 1
      shoot(boss)
      step(20)
      Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
      step(1)
      assert(game.wreck, "the wreck is gone")
      equal(game.player.health, 0, "health")
      equal(game.state, "ship_destroyed")
      for _ = 1, 66 do
         assert(not message_shown(), "message with the ship lost")
         equal(State.next_scene, nil, "scene during the destruction")
         step(1)
      end
      equal(game.state, "ship_destroyed")
      equal(State.next_scene, "game_over")
   end,

   ["the wreck hits nothing and can't be hit"] = function()
      local game, boss = start_fight()
      H.place("p", "waiting", 20, 200)
      shoot(boss)
      while #game.shockwaves > 0 do step(1) end
      local p, score = game.player, game.score
      local shot = Bullet.spawn(160, 64, "normal", "player")
      p.x, p.y = 160, 64
      Combat.shockwave(160, 64, 40, {only_enemies = true})
      step(5)
      equal(shot.dead, nil, "the shot")
      equal(p.health, 3, "health")
      equal(game.score, score, "score")
      equal(game.combo, 1, "combo")
      equal(#boss_draws(), 1, "sprites of the wreck")
   end,

   ["the wreck flashes pale, no more than three times in any second, whenever the Boss dies"] = function()
      for start = 0, 20 do
         local _, boss = start_fight()
         State.time = start / 60
         shoot(boss)
         local flashes, lit = {}, false
         for i = 1, DESTRUCTION_STEPS do
            local flash = boss_draws()[1].image == "silhouette"
            if flash and not lit then flashes[#flashes + 1] = i end
            lit = flash
            step(1)
         end
         local what = " when the Boss dies in step "..start
         assert(#flashes >= 3, #flashes.." flashes"..what)
         for i = 2, #flashes do
            local gap = flashes[i] - flashes[i - 1]
            assert(gap >= 20, "a flash "..gap.." steps after another"..what)
         end
      end
   end,
}
