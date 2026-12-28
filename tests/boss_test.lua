local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local Difficulty = require("src.difficulty")
local Enemy = require("src.enemy")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local equal, step, drawn = H.equal, H.step, H.drawn

---@param index integer of a part of the Boss's pattern
---@return integer steps
local function part_steps(index)
   return H.steps(Config.ENEMIES.B.behavior[index][2])
end

local SHOOTING, CALLING, REST = part_steps(1), part_steps(2), part_steps(3)
local PATTERN = SHOOTING + CALLING + REST

-- A Boss about to begin its pattern, against a ship nothing can hurt.
local function start_pattern(wave)
   local game = H.new_game(wave or 10)
   game.player.timers.invincible = math.huge
   game.formation_ready = true
   local boss = Enemy.spawn("B", 0, 5, "center")
   H.step_until(function() return boss.state == "active" end)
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

---@param wave integer
---@param rate string a key of Config.DIFFICULTY
---@param start integer the step before this part of the pattern
---@param length integer the steps of the part
---@param acting integer[]? the steps of earlier parts, to add to
---@return integer[] acting steps in which the Boss acts: the first one, then at this rate
local function acting_steps(wave, rate, start, length, acting)
   acting = acting or {}
   for i = 1, length, H.steps(Difficulty.value(rate, wave)) do acting[#acting + 1] = start + i end
   return acting
end

-- Fills the rows minions use, except the places listed as "row,col".
local function fill_minion_rows(free)
   for row = 4, 5 do
      for col = 0, 10 do
         if not free[row..","..col] then Enemy.spawn("r", row, col, "center") end
      end
   end
end

---@param share number of its full health
---@return table game
---@return table boss
local function start_damaged(share)
   local game, boss = start_pattern()
   boss.health = boss.max_health * share
   boss.vx = Config.ENEMIES.B.speed
   State.step_progress = 1
   return game, boss
end

---@param color integer
---@return integer
local function count_puffs(color)
   return #drawn({call = "circ_fill", color = color})
end

---@param share number of the Boss's full health
---@return number gray puffs on screen, on average
---@return number orange ones
local function smoke_at(share)
   start_damaged(share)
   step(120)
   local gray, orange, samples = 0, 0, 100
   for _ = 1, samples do
      step(13)
      gray += count_puffs(gfx.COLOR_LIGHT_GRAY)
      orange += count_puffs(gfx.COLOR_ORANGE)
   end
   return gray / samples, orange / samples
end

---@return number radius of the widest yellow circle over the Boss
---@return DrawCall circle
local function core_glow()
   local widest = assert(H.widest(drawn({call = "circ_fill", color = gfx.COLOR_YELLOW})), "the core doesn't glow")
   return widest.r, widest
end

---@param share number of the Boss's full health
---@return integer beats in ten seconds
local function count_beats(share)
   start_damaged(share)
   local beats, last, growing = 0, core_glow(), false
   for _ = 1, 600 do
      step(1)
      local radius = core_glow()
      if growing and radius < last then beats = beats + 1 end
      growing = radius > last
      last = radius
   end
   return beats
end

return {
   ["wave ten is the boss alone, in the middle"] = function()
      H.new_game()
      State.selected_wave = 10
      GamePlay.enter()
      local game = assert(State.game)
      H.step_until(function() return game.formation_ready end)
      equal(#game.enemies, 1)
      local boss = game.enemies[1]
      equal(boss.kind, "B")
      equal(boss.x, 160)
      equal(boss.y, Config.ENEMIES.B.home_y)
      equal(boss.health, Difficulty.value("boss_health", 10))
   end,

   ["the boss shoots, calls minions, rests, then starts over"] = function()
      local game, boss = start_pattern()
      local shots, minions = watch(game, boss, 2 * PATTERN)
      local expected_shots, expected_minions = {}, {}
      for _, start in ipairs({0, PATTERN}) do
         acting_steps(10, "boss_shoot_rate", start, SHOOTING, expected_shots)
         acting_steps(10, "boss_spawn_rate", start + SHOOTING, CALLING, expected_minions)
      end
      check_frames(shots, expected_shots, "shots")
      check_frames(minions, expected_minions, "minions")
   end,

   ["the boss is tougher and attacks faster in the second cycle"] = function()
      local game, first_boss = start_pattern(10)
      local first_shots, first_minions = watch(game, first_boss, PATTERN)
      local next_game, boss = start_pattern(20)
      equal(boss.health, Difficulty.value("boss_health", 20))
      assert(boss.health > first_boss.max_health, "no tougher")
      local shots, minions = watch(next_game, boss, PATTERN)
      check_frames(shots, acting_steps(20, "boss_shoot_rate", 0, SHOOTING), "shots")
      check_frames(minions, acting_steps(20, "boss_spawn_rate", SHOOTING, CALLING), "minions")
      assert(shots[2] < first_shots[2] and minions[2] < first_minions[2], "no faster")
   end,

   ["a minion flies from the boss to the only free place"] = function()
      local game, boss = start_pattern()
      fill_minion_rows({["5,2"] = true})
      step(SHOOTING)
      local before = #game.enemies
      step(1)
      equal(#game.enemies, before + 1)
      local minion = game.enemies[#game.enemies]
      assert(minion.kind == "p" or minion.kind == "k", "called a "..minion.kind)
      local speed = Config.FORMATION.fly_in_speeds.center / 60
      assert(math.abs(minion.x - boss.x) <= speed + 1 and math.abs(minion.y - boss.y) <= speed + 1,
         "did not start at the boss")
      local x, y = minion.x, minion.y
      step(1)
      H.near(math.sqrt((minion.x - x) ^ 2 + (minion.y - y) ^ 2), speed, "minion speed")
      H.step_until(function() return minion.state ~= "entering" end)
      equal(minion.x, 88)
      equal(minion.y, Config.FORMATION.y + 5 * Config.FORMATION.spacing_y)
      step(100)
      equal(#game.enemies, before + 1, "enemies with every place taken")
   end,

   ["the place of a dead minion is free again"] = function()
      local game = start_pattern()
      fill_minion_rows({})
      step(SHOOTING - 1)
      for _, e in ipairs(game.enemies) do
         if e.row == 4 and e.col == 7 then e.dead = true end
      end
      step(2)
      local minion = game.enemies[#game.enemies]
      equal(minion.row, 4)
      equal(minion.col, 7)
      assert(minion.kind ~= "r", "no minion came")
   end,

   ["the Boss smokes below two thirds of its health"] = function()
      local gray, orange = smoke_at(0.67)
      equal(gray + orange, 0, "smoke at 67%")
      gray, orange = smoke_at(0.66)
      assert(gray > 3, "no smoke at 66%")
      equal(orange, 0, "orange smoke at 66%")
   end,

   ["the smoke is about three times as dense below one third, with some orange"] = function()
      local light = smoke_at(0.34)
      local gray, orange = smoke_at(0.33)
      local ratio = (gray + orange) / light
      assert(ratio > 2.5 and ratio < 3.5, "the smoke gets "..ratio.." times as dense")
      assert(orange > 0 and orange < gray, "orange "..orange..", gray "..gray)
   end,

   ["the smoke fades away once the Boss is gone"] = function()
      local game, boss = start_damaged(0.2)
      step(60)
      assert(count_puffs(gfx.COLOR_LIGHT_GRAY) > 0, "no smoke")
      boss.dead = true
      step(60)
      equal(count_puffs(gfx.COLOR_LIGHT_GRAY) + count_puffs(gfx.COLOR_ORANGE), 0, "smoke")
      equal(#game.enemies, 0)
   end,

   ["a yellow glow pulses over the Boss's core, faster below one third"] = function()
      local calm, hurt = count_beats(1), count_beats(0.3)
      assert(calm >= 5 and calm <= 8, calm.." beats in ten seconds")
      assert(hurt >= 1.8 * calm, hurt.." beats when nearly beaten, "..calm.." before")
   end,

   ["the pulse doesn't jump when it gets faster"] = function()
      local _, boss = start_damaged(0.4)
      step(400)
      local before = core_glow()
      boss.health = boss.max_health * 0.3
      step(1)
      assert(math.abs(core_glow() - before) < 1, "it jumped")
   end,

   ["the Boss shudders up and down below one third, and is drawn at its real x"] = function()
      for _, share in ipairs({1, 0.34, 0.33}) do
         local _, boss = start_damaged(share)
         local shifts, calm, longest_calm, last = 0, 0, 0, 0
         for _ = 1, 216 do
            step(1)
            local sprite = drawn({sprite = "B"})[1]
            equal(sprite.x + sprite.w / 2, math.floor(boss.x), "drawn x")
            local offset = sprite.y + sprite.h / 2 - boss.y
            assert(offset == 0 or offset == 1, "moved "..offset.." pixels")
            local _, glow = core_glow()
            equal(glow.x, math.floor(boss.x), "glow x")
            equal(glow.y, boss.y + offset, "glow y")
            calm += 1
            if offset ~= last then shifts, calm = shifts + 1, 0 end
            longest_calm = math.max(longest_calm, calm)
            last = offset
         end
         if share < 1 / 3 then
            assert(shifts >= 12, "only "..shifts.." shifts in three shudders")
            assert(longest_calm >= 52 and longest_calm <= 60, "calm for "..longest_calm.." steps")
         else
            equal(shifts, 0, "shudder at "..share)
         end
      end
   end,

   ["the shudder and the smoke leave the Boss's flight and hitbox alone"] = function()
      local flights = {}
      for i, share in ipairs({1, 0.2}) do
         local _, boss = start_damaged(share)
         flights[i] = {}
         for frame = 1, 400 do
            step(1)
            flights[i][frame] = boss.x..","..boss.y
         end
      end
      equal(table.concat(flights[2], " "), table.concat(flights[1], " "), "flight")

      local game, boss = start_damaged(0.2)
      for _ = 1, 72 do
         step(1)
         if drawn({sprite = "B"})[1].y + 32 > boss.y then break end
      end
      equal(drawn({sprite = "B"})[1].y + 32, boss.y + 1, "drawn y in a shudder")
      boss.timers.invincible = 0
      local health = boss.health
      game.bullets = {}
      Bullet.spawn(boss.x, boss.y + 31.5, "normal", "player")
      Combat.update_bullets(game)
      equal(boss.health, health, "near miss")
      Bullet.spawn(boss.x, boss.y + 30.5, "normal", "player")
      Combat.update_bullets(game)
      equal(boss.health, health - 1, "hit")
   end,
}
