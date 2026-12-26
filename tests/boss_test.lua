-- The Boss fight: 180 frames of shooting, 180 of calling minions, 180 of rest.
local Config = require("src.config")
local Enemy = require("src.enemy")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local equal, step = H.equal, H.step

local PHASE = 180

-- A Boss about to begin its pattern, against a ship nothing can hurt.
local function start_fight(wave)
   local game = H.new_game(wave or 10)
   game.player.timers.invincible = math.huge
   game.formation_ready = true
   local boss = Enemy.spawn("B", 0, 5, "center")
   while boss.state ~= "active" do step(1) end
   return game, boss
end

-- The frames in which the Boss shot and called a minion. Minions are removed at
-- once, so that every shot is the Boss's.
local function watch(game, boss, frames)
   local shots, minions, seen = {}, {}, {}
   for frame = 1, frames do
      step(1)
      for _, bullet in ipairs(game.bullets) do
         if not seen[bullet] then shots[#shots + 1] = frame end
         seen[bullet] = true
      end
      for _, e in ipairs(game.enemies) do
         if e ~= boss then
            minions[#minions + 1] = frame
            e.dead = true
         end
      end
   end
   return shots, minions
end

local function check_frames(actual, expected, what)
   equal(table.concat(actual, " "), table.concat(expected, " "), what)
end

-- Fills the rows minions use, except the places listed as "row,col".
local function fill_minion_rows(free)
   for row = 4, 5 do
      for col = 0, 10 do
         if not free[row..","..col] then Enemy.spawn("r", row, col, "center") end
      end
   end
end

return {
   ["wave ten is the boss alone, in the middle"] = function()
      H.new_game()
      State.selected_wave = 10
      GamePlay.enter()
      local game = State.game
      for _ = 1, 400 do
         step(1)
         if game.formation_ready then break end
      end
      equal(#game.enemies, 1)
      local boss = game.enemies[1]
      equal(boss.kind, "B")
      equal(boss.x, 160)
      equal(boss.y, Config.ENEMIES.B.home_y)
      equal(boss.health, 50)
   end,

   ["the boss shoots, calls minions, rests, then starts over"] = function()
      local game, boss = start_fight()
      local shots, minions = watch(game, boss, 2 * 3 * PHASE)
      local expected_shots, expected_minions = {}, {}
      for _, start in ipairs({0, 540}) do
         for i = 0, 8 do expected_shots[#expected_shots + 1] = start + 1 + i * 20 end
         for i = 0, 3 do expected_minions[#expected_minions + 1] = start + PHASE + 1 + i * 45 end
      end
      check_frames(shots, expected_shots, "shots")
      check_frames(minions, expected_minions, "minions")
   end,

   ["the boss is tougher and attacks faster in the second cycle"] = function()
      local game, boss = start_fight(20)
      equal(boss.health, 62.5)
      local shots, minions = watch(game, boss, 3 * PHASE)
      check_frames(shots, {1, 19, 37, 55, 73, 91, 109, 127, 145, 163}, "shots")
      equal(#minions, 5)
   end,

   ["a minion flies from the boss to the only free place"] = function()
      local game, boss = start_fight()
      fill_minion_rows({["5,2"] = true})
      step(PHASE)
      local before = #game.enemies
      step(1)
      equal(#game.enemies, before + 1)
      local minion = game.enemies[#game.enemies]
      assert(minion.kind == "p" or minion.kind == "k", "called a "..minion.kind)
      assert(math.abs(minion.x - boss.x) < 5 and math.abs(minion.y - boss.y) < 5, "did not start at the boss")
      local x, y = minion.x, minion.y
      step(1)
      H.near(math.sqrt((minion.x - x) ^ 2 + (minion.y - y) ^ 2), 5, "minion speed")
      while minion.state == "entering" do step(1) end
      equal(minion.x, 88)
      equal(minion.y, Config.FORMATION.y + 5 * Config.FORMATION.spacing_y)
      step(100)
      equal(#game.enemies, before + 1, "enemies with every place taken")
   end,

   ["the place of a dead minion is free again"] = function()
      local game = start_fight()
      fill_minion_rows({})
      step(PHASE - 1)
      for _, e in ipairs(game.enemies) do
         if e.row == 4 and e.col == 7 then e.dead = true end
      end
      step(2)
      local minion = game.enemies[#game.enemies]
      equal(minion.row, 4)
      equal(minion.col, 7)
      assert(minion.kind ~= "r", "no minion came")
   end,
}
