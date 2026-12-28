local Audio = require("src.audio")
local Config = require("src.config")
local Difficulty = require("src.difficulty")
local Enemy = require("src.enemy")
local H = require("tests.helper")
local Player = require("src.player")
local SlowMotion = require("src.slow_motion")
local equal = H.equal
local HEAT = Config.HEAT

---@param e Enemy
---@param action string an action of its behavior, which it does next
local function about_to(e, action)
   for step, behavior in ipairs(Enemy.config(e).behavior) do
      if behavior[1] == action then e.step, e.step_time = step, 0 end
   end
end

---@param game Game
---@param heat number what the cannons hold just before the Tap
---@return integer times the Heat Cue starts during a Tap
local function heat_cues(game, heat)
   return H.count_sounds("heat_high", function()
      H.step(1, true)
      game.player.heat = heat
      H.step(1)
   end)
end

local function keep_ship_away()
   State.game.player.x = 300
end

return {
   ["every Enemy that shoots has the sound of enemy shots, once for each shot"] = function()
      for kind, action in pairs({p = "shoot", P = "shoot_aimed", B = "shoot_loop"}) do
         local game = H.new_game()
         local e = H.place(kind, "active", 80, 60)
         about_to(e, action)
         e.warned = true
         equal(H.sound_names(H.record_sounds(function() H.step(1) end)), "enemy_shot", kind)
         equal(H.count_shots(game, "enemy"), 1, kind.."'s shots")
      end
   end,

   ["an Absorber spits with the sound of enemy shots"] = function()
      H.new_game()
      H.place("a", "active", 80, 60).stored = 2
      local spacing = math.ceil(Config.ENEMIES.a.spit_interval * 60)
      equal(H.sound_names(H.record_sounds(function() H.step(spacing + 2) end)), "enemy_shot enemy_shot")
   end,

   ["an Attack Warning sounds as it starts, once, for a shot and for a dive"] = function()
      for kind, action in pairs({p = "shoot", P = "shoot_aimed", k = "dive", K = "dive"}) do
         H.new_game(9)
         local e = H.place(kind, "active", 80, 60)
         about_to(e, action)
         local before = H.sound_names(H.record_sounds(function()
            H.step_until(function() return e.timers.warning end)
         end))
         equal(before, "attack_warning", kind)
         local left = math.floor(e.timers.warning * 60 + 0.5) - 1
         equal(H.sound_names(H.record_sounds(function() H.step(left) end)), "", kind.." while it blinks")
      end
   end,

   ["a Diver sounds once as it leaves the Formation"] = function()
      for _, kind in ipairs({"k", "K"}) do
         H.new_game()
         local e = H.place(kind, "active", 80, 60)
         about_to(e, "dive")
         e.warned = true
         equal(H.sound_names(H.record_sounds(function() H.step(1) end)), "dive", kind)
         equal(e.state, "diving", kind.."'s state")
         equal(H.sound_names(H.record_sounds(function()
            H.step_until(function()
               keep_ship_away()
               return e.state == "returning"
            end)
         end)), "", kind.." on its way down")
      end
   end,

   ["the Heat Cue sounds with the Tap that makes the bar blink, and not with those above"] = function()
      local game = H.new_game()
      equal(heat_cues(game, HEAT.warning - 0.1), 1, "a Tap across the threshold")
      equal(heat_cues(game, HEAT.warning + 1), 0, "a Tap above it")
      equal(heat_cues(game, HEAT.rearm - HEAT.per_tap), 0, "a Tap below it")
      equal(heat_cues(game, HEAT.warning - HEAT.per_tap + 1), 1, "a Tap across it again")
   end,

   ["while Heat hovers around the threshold its Cue sounds once, and again after the cannons have cooled"] = function()
      local game = H.new_game()
      local below_warning = HEAT.warning - HEAT.per_tap + 5
      local still_warm, cool = (HEAT.warning + HEAT.rearm) / 2, HEAT.rearm - 0.5
      for _, case in ipairs({{still_warm, 1}, {still_warm, 0}, {cool, 0}, {still_warm, 1}}) do
         local fades_to, cues = case[1], case[2]
         equal(heat_cues(game, below_warning), cues, "Cues of the Tap before Heat fades to "..fades_to)
         equal(H.count_sounds("heat_high", function()
            H.step_until(function() return game.player.heat < fades_to end)
         end), 0, "Cues as Heat fades to "..fades_to)
      end
   end,

   ["a Burnout has no Heat Cue, whatever caused it"] = function()
      local game = H.new_game()
      heat_cues(game, HEAT.warning - 0.1)
      equal(heat_cues(game, HEAT.limit - 1), 0, "too many Taps")
      equal(game.player.state, "burnout")
      game = H.new_game()
      equal(H.count_sounds("heat_high", function() H.hold_until(game, "burnout") end), 0, "too long a Hold")
      equal(game.player.heat > 0, true, "Heat after a long Hold")
   end,

   ["the powerup Cue sounds once, a second before each powerup ends"] = function()
      for _, kind in ipairs({"rapid_fire", "piercing", "shield"}) do
         local game = H.new_game()
         H.arm(game, {kind})
         local steps = Config.POWERUPS[kind].duration * 60 - 60
         equal(H.sound_names(H.record_sounds(function() H.step(steps) end)), "", kind.." before its last second")
         equal(H.sound_names(H.record_sounds(function() H.step(1) end)), "powerup_ending", kind)
         equal(H.sound_names(H.record_sounds(function() H.step(120) end)), "", kind.." until after its end")
      end
   end,

   ["a powerup collected again has its Cue again, a second before its new end"] = function()
      for _, kind in ipairs({"rapid_fire", "piercing", "shield"}) do
         local game = H.new_game()
         local function cues(steps) return H.count_sounds("powerup_ending", function() H.step(steps) end) end
         H.arm(game, {kind})
         local steps = Config.POWERUPS[kind].duration * 60 - 60
         equal(cues(steps - 30), 0, kind.." the first time")
         H.arm(game, {kind})
         equal(cues(steps), 0, kind.." collected before its Cue")
         equal(cues(30), 1, kind.." in its last second")
         H.arm(game, {kind})
         equal(cues(steps), 0, kind.." collected after its Cue")
         equal(cues(60), 1, kind.." in its new last second")
      end
   end,

   ["each of two powerups has its own Cue"] = function()
      local game = H.new_game()
      H.arm(game, {"rapid_fire", "piercing"})
      equal(H.count_sounds("powerup_ending", function() H.step(300) end), 2)
   end,

   ["slow motion and a live reload don't repeat a Cue"] = function()
      local game = H.new_game()
      H.arm(game, {"piercing"})
      H.set_time_left(game, "piercing", 62)
      equal(H.count_sounds("powerup_ending", function()
         SlowMotion.trigger(game, "boss_death")
         for _ = 1, 90 do
            H.step(1)
            H.reload_audio()
         end
      end), 1)
   end,

   ["the powerup Cue waits while the ship is not in play"] = function()
      local game = H.new_game()
      H.arm(game, {"piercing"})
      H.set_time_left(game, "piercing", 61)
      Player.exit(game.player)
      equal(H.count_sounds("powerup_ending", function() H.step(40) end), 0)
   end,

   ["a hit that breaks the shield plays only the break, and one that doesn't only the hit"] = function()
      local game = H.new_game()
      H.arm(game, {"shield"})
      game.shield.health = 2
      equal(H.sound_names(H.record_sounds(function() H.hit_ship(game) end)), "hit", "the first hit")
      H.step(math.ceil(Config.ENEMY.invincible_duration * 60))
      equal(H.sound_names(H.record_sounds(function() H.hit_ship(game) end)), "shield_break", "the last hit")
      equal(game.shield, nil, "the shield")
   end,

   ["a shield that runs out doesn't sound broken"] = function()
      local game = H.new_game()
      H.arm(game, {"shield"})
      equal(H.count_sounds("shield_break", function()
         H.step_until(function() return not game.shield end)
      end), 0)
   end,

   ["a crowd's Attack Warnings and shots are thinned out, further than other sounds"] = function()
      for name, steps in pairs({attack_warning = 9, enemy_shot = 6}) do
         H.new_game()
         equal(H.count_sounds(name, function()
            for _ = 1, steps do
               Audio.play(name, 80)
               H.step(1)
            end
         end), 1, name.." from a crowd")
         equal(H.count_sounds(name, function() Audio.play(name, 80) end), 1, name.." after that")
      end
   end,

   ["two Divers that leave shortly one after the other are both heard, each from its side"] = function()
      H.new_game()
      local divers = {H.place("k", "active", 80, 60), H.place("k", "active", 240, 60)}
      local calls = H.record_sounds(function()
         for _, e in ipairs(divers) do
            about_to(e, "dive")
            e.warned = true
            H.step(3)
         end
      end)
      local dives = H.matching(calls, {name = "dive"})
      equal(#dives, 2, "sounds")
      H.near(dives[1].pan, -0.25, "the left one")
      H.near(dives[2].pan, 0.25, "the right one")
   end,

   ["the fastest volley of one Enemy keeps a sound for each shot"] = function()
      H.new_game(100)
      about_to(H.place("B", "active", 160, 60), "shoot_loop")
      local calls = H.record_sounds(function() H.step(120) end)
      local interval = H.steps(Difficulty.value("boss_shoot_rate", 100))
      equal(H.count_calls(calls, "synth.sfx", "enemy_shot"), math.ceil(120 / interval))
   end,

   ["the Heat and powerup Cues are in tune with F"] = function()
      for _, name in ipairs({"heat_high", "powerup_ending"}) do
         H.near(H.semitones_above_f4(require("instruments."..name).freq) % 12, 0, name)
      end
   end,
}
