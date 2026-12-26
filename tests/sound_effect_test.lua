local Audio = require("src.audio")
local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Enemy = require("src.enemy")
local H = require("tests.helper")
local Powerup = require("src.powerup")
local Score = require("src.score")
local SlowMotion = require("src.slow_motion")
local equal, near = H.equal, H.near

---The pan of the only sound effect of this name that starts during `run`.
---@param name string
---@param run fun()
---@return number|nil
local function pan_of(name, run)
   local pan, count = nil, 0
   for _, made in ipairs(H.record_sounds(run)) do
      if made.call == "synth.sfx" and made.name == name then pan, count = made.pan, count + 1 end
   end
   equal(count, 1, "times "..name.." starts")
   return pan
end

---@param x number
---@param health integer
---@return fun() run the player's shot reaches a Shooter at `x`
local function shot_at(x, health)
   H.new_game()
   local e = H.place("p", "still", x, 100)
   e.health = health
   Bullet.spawn(x, 100, "normal", "player")
   return function() Combat.update_bullets(State.game) end
end

---@param kind string an enemy's letter
---@param stored integer shots it holds
---@return fun(game: table)
local function shoot_at(kind, stored)
   return function(game)
      H.place(kind, "still", 80, 100).stored = stored
      Bullet.spawn(80, 100, "normal", "player")
      Combat.update_bullets(game)
   end
end

---What makes each sound of the field start at x = 80, a quarter of the field from the left.
---@type table<string, fun(game: table)>
local FIELD_SOUNDS = {
   reflect = shoot_at("r", 0),
   absorb = shoot_at("a", 0),
   absorber_burst = shoot_at("a", 3),
   elite_absorber_burst = shoot_at("A", 5),
   powerup_drop = function() Powerup.spawn(80, 100, "health") end,
   powerup = function(game) Powerup.collect(game, {x = 80, y = 100, kind = "health"}) end,
   player_hit = function(game)
      game.player.x = 80
      Combat.hit_player(game, 1)
   end,
   hit = function(game)
      game.player.x = 80
      Powerup.apply(game, "shield")
      Bullet.spawn(80, game.player.y, "normal", "enemy")
      Combat.update_bullets(game)
   end,
   settle = function(game)
      local e = H.place("p", "entering", 80, 100)
      e.home_x = 80
      Enemy.update(game)
   end,
   shot = function(game)
      H.place("a", "waiting", 80, 100).stored = 1
      Enemy.update(game)
   end,
}

---The sounds of a new best Combo and of the bursts of both Absorbers that start during `run`.
---@param run fun()
---@return string names oldest first, separated by spaces
local function rewards_and_bursts(run)
   local names = {}
   for _, made in ipairs(H.record_sounds(run)) do
      if made.name == "best_combo" or made.name and made.name:match("burst$") then names[#names + 1] = made.name end
   end
   return table.concat(names, " ")
end

---@type string[]
local MADE_BY_THE_SYNTH = {
   "shot", "hit", "kill",
   "settle", "reflect", "absorb", "absorber_burst", "elite_absorber_burst",
   "powerup_drop", "powerup", "best_combo", "firework",
}

return {
   ["a hit and a kill come from where the enemy is"] = function()
      near(pan_of("hit", shot_at(80, 2)), -0.25, "hit halfway to the left")
      near(pan_of("kill", shot_at(240, 1)), 0.25, "kill halfway to the right")
      near(pan_of("kill", shot_at(160, 1)), 0, "kill in the middle")
   end,

   ["the same sound asked for twice within 50 ms starts once"] = function()
      H.new_game()
      equal(H.count_sounds("kill", function()
         Audio.play("kill", 40)
         Audio.play("kill", 280)
         H.step(2)
         Audio.play("kill")
      end), 1, "starts within 50 ms")
      equal(H.count_sounds("hit", function() Audio.play("hit") end), 1, "starts of another sound")
      H.step(1)
      equal(H.count_sounds("kill", function() Audio.play("kill") end), 1, "starts after 50 ms")
   end,

   ["every sound of the field comes from where it happens"] = function()
      for name, happen in pairs(FIELD_SOUNDS) do
         local game = H.new_game()
         game.time_scale.enemies = 1 / 60
         near(pan_of(name, function() happen(game) end), -0.25, name)
      end
   end,

   ["the ship's sounds come from the ship"] = function()
      local game = H.new_game()
      local function on_the_left(frames, held)
         return function()
            for _ = 1, frames do
               game.player.x = 80
               H.step(1, held)
            end
         end
      end
      near(pan_of("charging", on_the_left(9, true)), -0.25, "charging")
      near(pan_of("charge_ready", on_the_left(60, true)), -0.25, "charge_ready")
      near(pan_of("burnout", on_the_left(60, true)), -0.25, "burnout")
      H.step(61)
      H.step(1, true)
      near(pan_of("shot", on_the_left(1, false)), -0.25, "shot")
   end,

   ["a sound from outside the field stays at the limit"] = function()
      H.new_game()
      near(pan_of("kill", function() Audio.play("kill", -200) end), -0.5, "far left")
      near(pan_of("hit", function() Audio.play("hit", 600) end), 0.5, "far right")
   end,

   ["slow motion doesn't hold a sound back for longer"] = function()
      local game = H.new_game()
      SlowMotion.trigger(game, "boss_death")
      H.step(5)
      Audio.play("kill")
      H.step(3)
      equal(H.count_sounds("kill", function() Audio.play("kill") end), 1)
   end,

   ["a charge always has its sound, and stopping it works after two in a row"] = function()
      H.new_game()
      local calls = H.record_sounds(function()
         Audio.play_charge("charging", 80)
         Audio.play_charge("charging", 80)
         Audio.stop_charge()
      end)
      equal(H.count_calls(calls, "synth.sfx", "charging"), 2, "starts")
      equal(H.count_calls(calls, "synth.stop", "charging"), 2, "stops")
   end,

   ["every instrument plays in the engine"] = function()
      H.new_game()
      local files = assert(io.popen("ls instruments"))
      local played = 0
      for file in files:lines() do
         local name = file:match("^(.+)%.lua$")
         assert(Audio.play(name, 80), name)
         played = played + 1
      end
      files:close()
      assert(played > 0, "no instruments found")
      synth.stop_all()
   end,

   ["a new best combo and the bursts of both absorbers each have their own sound"] = function()
      local game = H.new_game()
      game.combo = 3
      equal(rewards_and_bursts(function() Score.break_combo(game) end), "best_combo")
      equal(rewards_and_bursts(function() shoot_at("a", 3)(H.new_game()) end), "absorber_burst")
      equal(rewards_and_bursts(function() shoot_at("A", 5)(H.new_game()) end), "elite_absorber_burst")
      equal(rewards_and_bursts(function()
         Combat.kill_enemy(H.new_game(), H.place("A", "still", 80, 100))
      end), "elite_absorber_burst", "an elite absorber killed while it has room")
   end,

   ["a firework comes from where it goes off"] = function()
      local game = H.new_game()
      game.formation_ready = true
      game.timers.firework = 1 / 60
      local pan = pan_of("firework", function() H.step(1) end)
      local spark_pan = (game.particles[1].x - 160) / 160 * 0.5
      assert(math.abs(pan - spark_pan) < 0.05, "the sound is at "..pan.." and its sparks at "..spark_pan)
   end,

   ["the rebuilt sounds are made by the synth"] = function()
      for _, name in ipairs(MADE_BY_THE_SYNTH) do
         local instrument = require("instruments."..name)
         for _, part in ipairs(instrument.parts or {instrument}) do equal(part.sample, nil, name.."'s recording") end
      end
   end,
}
