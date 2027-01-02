local AchievementRules = require("src.achievement_rules")
local Achievements = require("src.achievements")
local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local Save = require("src.save")
local Score = require("src.score")
local equal = H.equal

local RULES = Config.ACHIEVEMENT_RULES
local BURST = Config.POWERUPS.rapid_fire.shots

---@param id string
---@param expected boolean
---@param what string
local function assert_unlocked(id, expected, what)
   equal(Achievements.is_unlocked(id), expected, id.." after "..what)
end

---@param wave integer
---@return Game game in which the fight of this Wave has just begun
local function start_fight(wave)
   local game = H.start_wave(wave)
   H.step_until(function() return game.player.state == "moving" end)
   game.timers.treasure = nil
   return game
end

---Clears the Wave without a hit on anything.
---@param game Game
local function clear(game)
   game.bullets = {}
   H.empty_wave(game)
   H.step(1)
   assert(game.state ~= "combat", "the Wave goes on")
end

---@param id string
---@param wave integer
---@param fight fun(game: Game)
---@param expected boolean
---@param what string
local function assert_clearing(id, wave, fight, expected, what)
   local game = start_fight(wave)
   fight(game)
   clear(game)
   assert_unlocked(id, expected, what.." in Wave "..wave)
end

local function do_nothing() end

local function tap()
   H.step(2, true)
   H.step(1)
end

---@param game Game
local function release_full_charge(game)
   H.hold_until(game, "charged")
   H.step(1)
end

---@param game Game
---@param offset number pixels from the ship's centre to the shot's
local function fly_past(game, offset)
   local ship = game.player
   local shot = Bullet.spawn(ship.x + offset, ship.y, "normal", "enemy")
   shot.vy = 0
   Combat.update_bullets(game)
   AchievementRules.watch_shots(game)
   shot.y = ship.y + 9
   AchievementRules.watch_shots(game)
   game.bullets = {}
end

---@param game Game
---@param kind string
---@param count integer? shots of the volley, 1 by default
local function miss(game, kind, count)
   local volley = Bullet.new_volley()
   for _ = 1, count or 1 do Bullet.spawn(5, -50, kind, "player", volley) end
   Combat.update_bullets(game)
   game.bullets = {}
end

---@param times integer
---@param act fun()
local function repeat_times(times, act)
   for _ = 1, times do act() end
end

---@param game Game
---@param count integer
local function lose_enemies(game, count)
   for i = 1, count do game.enemies[i].dead = true end
end

return {
   ["five shots that just miss the ship within 3 seconds unlock Bullet Ballet"] = function()
      local game = H.new_game()
      repeat_times(RULES.near_misses - 1, function() fly_past(game, 12) end)
      assert_unlocked("near_misses", false, "four")
      fly_past(game, -RULES.near_miss_distance)
      assert_unlocked("near_misses", true, "five")
   end,

   ["shots that pass too far away, through the ship or too slowly don't count for Bullet Ballet"] = function()
      local game = H.new_game()
      repeat_times(10, function() fly_past(game, RULES.near_miss_distance + 1) end)
      game.player.timers.invincible = 10
      repeat_times(10, function() fly_past(game, 4) end)
      for _ = 1, 10 do
         fly_past(game, 12)
         game.seconds = game.seconds + RULES.near_miss_duration / (RULES.near_misses - 1) + 0.01
      end
      assert_unlocked("near_misses", false, "shots that don't count")
   end,

   ["a hit starts Bullet Ballet over, and a shot that the shield takes doesn't count"] = function()
      local game = H.new_game()
      repeat_times(RULES.near_misses - 1, function() fly_past(game, 12) end)
      H.hit_ship(game)
      fly_past(game, 12)
      assert_unlocked("near_misses", false, "a hit")
      game = H.new_game()
      for _ = 1, 10 do
         H.arm(game, {"shield"})
         fly_past(game, 12)
      end
      assert_unlocked("near_misses", false, "ten shots on the shield")
   end,

   ["a shot in flight counts once, as it passes the ship"] = function()
      local game = H.new_game()
      for i = 1, RULES.near_misses do
         local ship = game.player
         ship.vx, ship.target_vx = 0, 0
         ship.state = "pacifist"
         ship.timers = {pacifist = 100}
         Bullet.spawn(ship.x + 12, ship.y - 20, "normal", "enemy")
         H.step(25)
         equal(#game.deeds.near_misses, i, "near misses")
      end
      assert_unlocked("near_misses", true, "five")
   end,

   ["clearing a Wave without losing health unlocks Untouchable, from Wave 5 on"] = function()
      local id = "wave_without_damage"
      assert_clearing(id, RULES.first_hard_wave - 1, do_nothing, false, "no hit")
      assert_clearing(id, RULES.first_hard_wave, H.hit_ship, false, "a hit")
      assert_clearing(id, RULES.first_hard_wave, do_nothing, true, "no hit")
      assert_clearing(id, Config.WAVES_PER_CYCLE, do_nothing, true, "no hit")
   end,

   ["clearing a Wave without a Charged Release unlocks Small Arms, from Wave 5 on"] = function()
      local id = "wave_without_charged_shot"
      assert_clearing(id, RULES.first_hard_wave - 1, tap, false, "a Tap")
      assert_clearing(id, RULES.first_hard_wave, release_full_charge, false, "a Charged Release")
      assert_clearing(id, RULES.first_hard_wave, tap, true, "a Tap")
   end,

   ["clearing any Wave without a Tap or an unfinished Charge unlocks Big Friggin' Gun"] = function()
      local id = "wave_with_full_charges"
      assert_clearing(id, 1, tap, false, "a Tap")
      assert_clearing(id, 1, function()
         H.step(20, true)
         H.step(1)
      end, false, "an unfinished Charge")
      assert_clearing(id, 1, release_full_charge, true, "a Charged Release")
   end,

   ["each Wave starts over"] = function()
      local game = start_fight(RULES.first_hard_wave)
      H.hit_ship(game)
      tap()
      clear(game)
      H.step_until(function() return game.wave == RULES.first_hard_wave + 1 end)
      H.step_until(function() return game.player.state == "moving" end)
      clear(game)
      assert_unlocked("wave_without_damage", true, "a better Wave")
      assert_unlocked("wave_with_full_charges", true, "a better Wave")
   end,

   ["ten misses in a row with most Enemies alive unlock Warning Shots"] = function()
      local game = start_fight(1)
      repeat_times(RULES.misses - 1, function() miss(game, "normal") end)
      assert_unlocked("misses_in_a_row", false, "nine")
      miss(game, "charged")
      assert_unlocked("misses_in_a_row", true, "ten")
   end,

   ["a hit or too few Enemies start Warning Shots over"] = function()
      local game = start_fight(1)
      repeat_times(RULES.misses - 1, function() miss(game, "normal") end)
      local e = H.place("r", "still", 80, 100)
      Bullet.spawn(e.x, e.y, "normal", "player")
      Combat.update_bullets(game)
      miss(game, "normal")
      assert_unlocked("misses_in_a_row", false, "a hit on a Reflector")
      game = start_fight(1)
      local size = game.deeds.wave_size
      lose_enemies(game, size - math.ceil(RULES.alive_share * size) + 1)
      repeat_times(RULES.misses, function() miss(game, "normal") end)
      assert_unlocked("misses_in_a_row", false, "too few Enemies")
   end,

   ["the Treasure and the Boss's minions aren't among the Enemies of the Wave"] = function()
      local game = start_fight(1)
      local size = game.deeds.wave_size
      equal(size, #game.enemies, "Enemies of the Wave")
      lose_enemies(game, size - math.ceil(RULES.alive_share * size) + 1)
      repeat_times(5, function() H.place("treasure", "still", 80, 40) end)
      repeat_times(RULES.misses, function() miss(game, "normal") end)
      assert_unlocked("misses_in_a_row", false, "misses beside a Treasure")
   end,

   ["three whole bursts of Rapid Fire that miss in a row unlock Spray and Pray"] = function()
      local game = H.new_game()
      repeat_times(RULES.missed_bursts - 1, function() miss(game, "rapid_fire", BURST) end)
      miss(game, "charged")
      miss(game, "piercing", BURST)
      assert_unlocked("missed_bursts_in_a_row", true, "three, with a Charged Shot between them")
   end,

   ["a normal shot, a broken off burst or a hit starts Spray and Pray over"] = function()
      for what, interrupt in pairs({
         ["a normal shot"] = function(game) miss(game, "normal") end,
         ["a broken off burst"] = function(game) miss(game, "rapid_fire", BURST - 1) end,
         ["a hit"] = function(game)
            local e = H.place("p", "still", 80, 100)
            Bullet.spawn(e.x, e.y, "normal", "player")
            Combat.update_bullets(game)
            game.bullets = {}
         end,
      }) do
         local game = H.new_game()
         repeat_times(RULES.missed_bursts - 1, function() miss(game, "rapid_fire", BURST) end)
         interrupt(game)
         miss(game, "rapid_fire", BURST)
         assert_unlocked("missed_bursts_in_a_row", false, what)
      end
   end,

   ["beating a Boss unlocks Our Base Now"] = function()
      local game = H.new_game(Config.WAVES_PER_CYCLE)
      local boss = H.place("B", "still")
      boss.health = 2
      Bullet.spawn(boss.x, boss.y, "normal", "player")
      Combat.update_bullets(game)
      assert_unlocked("boss_beaten", false, "a hit on the Boss")
      boss.timers.invincible = 0
      boss.health = 1
      Bullet.spawn(boss.x, boss.y, "normal", "player")
      Combat.update_bullets(game)
      assert_unlocked("boss_beaten", true, "the last hit")
   end,

   ["reaching Cycle 3 unlocks I Want More"] = function()
      local first = (RULES.cycle - 1) * Config.WAVES_PER_CYCLE + 1
      H.start_wave(first - 1)
      H.step(2)
      assert_unlocked("third_cycle", false, "the Wave before it")
      H.start_wave(first)
      H.step(2)
      assert_unlocked("third_cycle", true, "its first Wave")
   end,

   ["a Combo of 15 unlocks On a Roll"] = function()
      local game = H.new_game()
      repeat_times(RULES.combo - 1, function() Score.hit(game, 80, 80) end)
      assert_unlocked("combo", false, "14 hits")
      Score.hit(game, 80, 80)
      assert_unlocked("combo", true, "15 hits")
   end,

   ["Pest Control counts destroyed Enemies over all Runs, but no Treasure"] = function()
      H.new_game()
      State.achievements = Achievements.load({
         achievements = {counts = {enemies_destroyed = RULES.enemies_destroyed - 2}},
      })
      local game = assert(State.game)
      Combat.kill_enemy(game, H.place("treasure", "still"))
      Combat.kill_enemy(game, H.place("p", "still"))
      equal(Achievements.progress("enemies_destroyed"), RULES.enemies_destroyed - 1, "count")
      assert_unlocked("enemies_destroyed", false, "one too few")
      Combat.kill_enemy(game, H.place("k", "still"))
      assert_unlocked("enemies_destroyed", true, "the last one")
   end,

   ["an Enemy that crashes into the ship isn't destroyed by the player"] = function()
      local game = H.new_game()
      H.place("p", "still", game.player.x, game.player.y)
      Combat.update_contacts(game)
      equal(Achievements.progress("enemies_destroyed"), 0, "count")
   end,

   ["the count is saved when a Wave is cleared and when the Run ends"] = function()
      for what, finish in pairs({["a cleared Wave"] = clear, ["a lost ship"] = H.lose_ship}) do
         neko.save({})
         local game = start_fight(1)
         Combat.kill_enemy(game, game.enemies[1])
         finish(game)
         equal(neko.load().achievements.counts.enemies_destroyed, 1, "count after "..what)
      end
   end,

   ["an unlocked achievement is there after a restart and isn't announced again"] = function()
      neko.save({version = Config.RULES_VERSION, scores = {500, 0, 0, 0, 0}, max_wave = 4})
      local game = H.new_game()
      game.combo = RULES.combo - 1
      Score.hit(game, 80, 80)
      State.achievements = Achievements.load(Save.read())
      assert_unlocked("combo", true, "a restart")
      game.notice = nil
      Achievements.update_notice(game, 0)
      equal(game.notice, nil, "notice")
      equal(neko.load().scores[1], 500, "best score")
   end,

   ["a save with damaged achievements starts them over"] = function()
      H.new_game()
      for _, damaged in ipairs({5, "text", {unlocked = 3, counts = {enemies_destroyed = "many"}}, {1, 2}}) do
         State.achievements = Achievements.load({achievements = damaged})
         equal(Achievements.count_unlocked(), 0, "unlocked")
         equal(Achievements.progress("enemies_destroyed"), 0, "count")
      end
   end,

   ["nothing unlocks or counts in the Demo and the Tutorial"] = function()
      for _, kind in ipairs({"demo", "tutorial"}) do
         local game = H.start_game(kind, RULES.cycle * Config.WAVES_PER_CYCLE)
         H.fly_until(function() return game.player.state == "moving" end)
         repeat_times(RULES.combo, function() Score.hit(game, 80, 80) end)
         repeat_times(RULES.near_misses, function() fly_past(game, 12) end)
         repeat_times(RULES.misses, function() miss(game, "rapid_fire", BURST) end)
         game.enemies[1].health = 0
         Combat.kill_enemy(game, game.enemies[1])
         H.empty_wave(game)
         H.fly(1)
         equal(Achievements.count_unlocked(), 0, kind.."'s achievements")
         equal(Achievements.progress("enemies_destroyed"), 0, kind.."'s count")
      end
   end,

   ["two achievements at once show one after the other in the left panel, each with its sound"] = function()
      local game = H.new_game()
      game.time_scale.ship = 0
      Achievements.unlock(game, "near_misses")
      Achievements.unlock(game, "combo")
      local starts = H.count_sounds("achievement", function() H.step(1) end)
      equal(starts, 1, "sounds of the first")
      equal(H.find_text(GamePlay, "Bullet Ballet"), nil, "a name on a line that is too long")
      for _, line in ipairs({"Unlocked", "Bullet", "Ballet"}) do
         local call = assert(H.find_text(GamePlay, line), "no "..line)
         assert(call.x < 0 and call.y >= 200 and call.y + 12 <= Config.FIELD.height, line.." is outside its place")
      end
      equal(H.find_text(GamePlay, "On a Roll"), nil, "the second at the same time")
      starts = H.count_sounds("achievement", function() H.step(H.steps(Config.ACHIEVEMENT_NOTICE_DURATION) + 1) end)
      equal(starts, 1, "sounds of the second")
      assert(H.find_text(GamePlay, "On a Roll"), "the second doesn't show")
      H.step(H.steps(Config.ACHIEVEMENT_NOTICE_DURATION) + 1)
      equal(H.find_text(GamePlay, "Unlocked"), nil, "a notice after both")
   end,

   ["every name fits two lines of the panel"] = function()
      for _, entry in ipairs(Config.ACHIEVEMENTS) do
         local game = H.new_game()
         game.notice = {name = entry.name, timers = {left = 1}}
         local lines = {}
         for _, call in ipairs(H.record_draws(GamePlay.draw)) do
            if call.text and call.x < 0 and call.y > 200 then lines[#lines + 1] = call.text end
         end
         assert(#lines <= 2, entry.name.." takes "..#lines.." lines")
         for _, line in ipairs(lines) do assert(#line <= 12, line.." is too long") end
      end
   end,
}
