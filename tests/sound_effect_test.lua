local Audio = require("src.audio")
local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local Enemy = require("src.enemy")
local H = require("tests.helper")
local Player = require("src.player")
local Powerup = require("src.powerup")
local Score = require("src.score")
local SlowMotion = require("src.slow_motion")
local equal, near, steps = H.equal, H.near, H.steps

---@type number semitones above A4
local F5 = 8

---@param name string a sound effect that starts once during `run`
---@param run fun()
---@return number|nil pan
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

---@type table<string, fun(game: table)> what makes each sound start at x = 80, a quarter of the field from the left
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
   shield_break = function(game)
      game.player.x = 80
      Powerup.apply(game, "shield")
      Bullet.spawn(80, game.player.y, "normal", "enemy")
      Combat.update_bullets(game)
   end,
   attack_warning = function(game)
      local e = H.place("p", "active", 80, 100)
      e.step = 2
      Enemy.update(game)
   end,
   dive = function(game)
      local e = H.place("k", "active", 80, 100)
      e.step, e.warned = 2, true
      Enemy.update(game)
   end,
   heat_high = function(game)
      game.player.x, game.player.heat = 80, Config.HEAT.warning - 1
      Player.update(game.player, {true, false}, 0)
   end,
   powerup_ending = function(game)
      game.player.x = 80
      Powerup.apply(game, "piercing")
      game.player.powerups.timers.piercing = Config.POWERUP_ENDING
      game.time_scale.ship = 1 / 60
      Powerup.update_active(game)
   end,
   settle = function(game)
      local e = H.place("p", "entering", 80, 100)
      e.home_x = 80
      Enemy.update(game)
   end,
   enemy_shot = function(game)
      H.place("a", "waiting", 80, 100).stored = 1
      Enemy.update(game)
   end,
}

---@param instrument table
---@return table[]
local function parts_of(instrument)
   return instrument.parts or {instrument}
end

---@param envelope table a modulator that rises and then holds
---@param seconds number since the sound started
---@return number share of its amount, from 0 to 1
local function rise(envelope, seconds)
   return envelope.attack == 0 and 1 or util.clamp(seconds * 1000 / envelope.attack, 0, 1)
end

---@param part table
---@return number seconds until its pitch stops rising
local function pitch_rise_duration(part)
   for _, mod in ipairs(part.mods) do
      if mod.dest == synth.PITCH and mod.shape then return mod.attack / 1000 end
   end
   error("no pitch envelope")
end

---@param instrument table
---@param part table
---@param seconds number since the sound started
---@return number pitch in semitones above A4
local function pitch_at(instrument, part, seconds)
   local semitones = 12 * math.log(instrument.freq / 440, 2) + (part.transpose or 0)
   for _, mod in ipairs(part.mods) do
      if mod.dest == synth.PITCH and mod.shape then
         semitones = semitones + mod.amount * rise(mod, seconds)
      end
   end
   return semitones
end

---@param part table
---@return number seconds until its level starts to fall
local function full_level_duration(part)
   for _, mod in ipairs(part.mods) do
      if mod.dest == synth.LEVEL and mod.shape == synth.AHD then return (mod.attack + mod.hold) / 1000 end
   end
   error("no level envelope")
end

---@param run fun()
---@return string names of the new best Combo's sound and those of Absorber bursts, oldest first, separated by spaces
local function rewards_and_bursts(run)
   local names = {}
   for _, made in ipairs(H.record_sounds(run)) do
      if made.name == "best_combo" or made.name and made.name:match("burst$") then names[#names + 1] = made.name end
   end
   return table.concat(names, " ")
end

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
      local hold_delay, charge = steps(Config.PLAYER.hold_delay), steps(Config.PLAYER.charge_duration)
      near(pan_of("charging", on_the_left(hold_delay, true)), -0.25, "charging")
      near(pan_of("charge_ready", on_the_left(charge, true)), -0.25, "charge_ready")
      near(pan_of("burnout", on_the_left(steps(Config.PLAYER.burnout_duration), true)), -0.25, "burnout")
      H.step(steps(Config.PLAYER.cooldown_duration) + 1)
      H.step(1, true)
      near(pan_of("shot", on_the_left(1, false)), -0.25, "shot")
      game = H.new_game()
      on_the_left(hold_delay + charge, true)()
      near(pan_of("charged_shot", on_the_left(1, false)), -0.25, "charged_shot")
   end,

   ["the Charge's instrument climbs to the F of its Cue, and is loud for the whole Charge"] = function()
      local charging, cue = require("instruments.charging"), require("instruments.charge_ready")
      for _, part in ipairs(parts_of(charging)) do
         local duration = pitch_rise_duration(part)
         local last = pitch_at(charging, part, duration)
         near(last % 12, F5 % 12, "the note at the end")
         near(last - pitch_at(charging, part, 0), Config.SOUND.charge_rise, "the climb")
         assert(pitch_at(charging, part, duration - 0.1) < last - 0.5, "still rising just before")
         near(pitch_at(charging, part, duration + 1), last, "the note after that")
         assert(full_level_duration(part) > Config.PLAYER.charge_duration, "loud until the end")
      end
      local first = parts_of(charging)[1]
      near(pitch_at(charging, first, pitch_rise_duration(first)), F5, "the last note")
      near(pitch_at(cue, parts_of(cue)[1], 0), F5, "the Cue's note")
   end,

   ["in slow motion the Charge rises more slowly, and still reaches the F of its Cue as the Cue sounds"] = function()
      local charging = require("instruments.charging")
      local charge = steps(Config.PLAYER.charge_duration)
      local fastest_rise = 1.25 * Config.SOUND.charge_rise / charge
      local slowed_after = {boss_death = charge // 3, player_hit = charge * 3 // 4, none = math.huge}
      for slow_motion, slow_after in pairs(slowed_after) do
         local game = H.new_game()
         H.hold_until(game, "charging")
         local pitch, played = pitch_at(charging, charging.parts[1], 0), 0
         local sounding = setmetatable({}, {__index = charging})
         H.with_patched(synth, {set_freq = function(_, freq) sounding.freq = freq end}, function()
            while true do
               if played == slow_after then SlowMotion.trigger(game, slow_motion) end
               H.step(1, true)
               if game.player.state ~= "charging" then return end
               played = played + 1
               local before = pitch
               pitch = pitch_at(sounding, charging.parts[1], played / 60)
               assert(pitch >= before and pitch < before + fastest_rise, slow_motion..": "..before.." then "..pitch)
               local left = game.player.timers.charge / Config.PLAYER.charge_duration
               near(pitch, F5 - Config.SOUND.charge_rise * left, slow_motion..", with "..left.." left")
            end
         end)
         assert(played >= charge - 1, "steps "..played)
         assert(pitch > F5 - fastest_rise and pitch < F5 + 0.01, slow_motion.." ends at "..pitch)
      end
   end,

   ["the Charge sounds until the Cue takes over"] = function()
      H.new_game()
      local hold_delay = steps(Config.PLAYER.hold_delay)
      equal(#H.record_sounds(function() H.step(hold_delay - 1, true) end), 0, "sounds before the Hold")
      H.step(1, true)
      local charge = steps(Config.PLAYER.charge_duration)
      equal(#H.record_sounds(function() H.step(charge - 1, true) end), 0, "sounds while charging")
      local calls = H.record_sounds(function() H.step(1, true) end)
      equal(calls[1].call, "synth.stop")
      equal(calls[2].name, "charge_ready")
   end,

   ["leaving play stops the Charge"] = function()
      for _, leave in ipairs({"exit", "destroy"}) do
         local game = H.new_game()
         local calls = H.record_sounds(function()
            H.step(30, true)
            Player[leave](game.player)
         end)
         equal(H.count_calls(calls, "synth.stop", "charging"), 1, leave)
      end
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

   ["every instrument plays in the engine, without a recording"] = function()
      H.new_game()
      local files = assert(io.popen("ls instruments"))
      local played = 0
      for file in files:lines() do
         local name = file:match("^(.+)%.lua$")
         assert(Audio.play(name, 80), name)
         for _, part in ipairs(parts_of(require("instruments."..name))) do
            equal(part.sample, nil, name.."'s recording")
         end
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

   ["a shot that kills an Enemy makes one sound of its death"] = function()
      local death_sounds = {
         p = "kill", P = "kill", k = "kill", K = "kill", r = "kill", R = "kill", treasure = "kill",
         a = "absorber_burst", A = "elite_absorber_burst", B = "boss_explosion",
      }
      for kind, name in pairs(death_sounds) do
         local game = H.new_game()
         local e = H.place(kind, "still", 80, 100)
         e.health, e.stored = 1, Config.ENEMIES[kind].max_stored or 0
         local calls = H.record_sounds(function()
            Bullet.spawn(80, 100, "normal", "player")
            Combat.update_bullets(game)
         end)
         equal(H.count_calls(calls, "synth.sfx", name), 1, name.." of "..kind)
      end
      for kind, name in pairs({a = "kill", A = "elite_absorber_burst"}) do
         local game = H.new_game()
         game.time_scale.effects = 1
         H.place(kind, "still", 80, 100).health = 1
         Combat.shockwave(80, 100, 40, {only_enemies = true})
         local calls = H.record_sounds(function()
            H.with_patched(Powerup, {maybe_drop = function() end}, function() Combat.update_shockwaves(game) end)
         end)
         equal(H.sound_names(calls), name, kind.." in a shockwave")
      end
   end,

   ["a firework comes from where it goes off"] = function()
      local game = H.new_game()
      game.formation_ready = true
      game.timers.firework = 1 / 60
      local pan = pan_of("firework", function() H.step(1) end)
      local spark_pan = (game.particles[1].x - 160) / 160 * 0.5
      assert(math.abs(pan - spark_pan) < 0.05, "the sound is at "..pan.." and its sparks at "..spark_pan)
   end,
}
