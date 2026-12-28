local Bullet = require("src.bullet")
local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local Input = require("src.input")
local Player = require("src.player")
local H = require("tests.helper")
local equal, near, step, steps, hold_until = H.equal, H.near, H.step, H.steps, H.hold_until

local HOLD_DELAY = steps(Config.PLAYER.hold_delay)
local CHARGE = steps(Config.PLAYER.charge_duration)
local BURNOUT_DELAY = steps(Config.PLAYER.burnout_duration)
local COOLDOWN = steps(Config.PLAYER.cooldown_duration)
local VOLLEY_INTERVAL = steps(Config.POWERUPS.rapid_fire.interval)
local HEAT = Config.HEAT
---@type number what fades in one step
local COOLING = HEAT.cooling / 60
---@type number pixels in one step
local SPEED = Config.SPEEDS.normal.speed / 60
local LEFT, RIGHT = Config.PLAYER.size, Config.FIELD.right - Config.PLAYER.size

-- Plays rendered frames in which no game step runs, each reading Space as given.
local function poll(...)
   for _, held in ipairs({...}) do
      H.with_patched(input, {
         key_held = function(key) return held and key == input.KEY_SPACE end,
      }, function() Input.poll(State.input) end)
   end
end

-- One game step that sees only what `poll` has read.
local function step_after_polls()
   GamePlay.update(1 / 60)
   Input.end_step(State.input)
end

-- A game with these powerups in which the button has just been tapped. The tap's
-- shot appears in the last frame played.
local function tap_with(powerups)
   local game = H.new_game()
   H.arm(game, powerups)
   step(1, true)
   step(1)
   equal(#game.bullets, 1, "shots at once")
   return game
end

local function tap()
   step(1, true)
   step(1)
end

-- Taps, then taps again so that the second release comes `gap` frames after the
-- first one. Both must turn the ship; returns how many shots they fired.
local function shots_from_two_taps(gap, powerups)
   local game = H.new_game()
   H.arm(game, powerups or {})
   step(1, true)
   step(1)
   equal(game.player.dir, -1, "direction after one tap")
   step(gap - 2)
   step(1, true)
   step(1)
   equal(game.player.dir, 1, "direction after two taps")
   return #game.bullets
end

return {
   ["a tap turns the ship around and fires"] = function()
      local game = H.new_game()
      step(3, true)
      step(1)
      equal(game.player.state, "moving")
      equal(game.player.dir, -1)
      equal(#game.bullets, 1)
      equal(game.bullets[1].kind, "normal")
   end,

   ["a press shorter than a hold leaves the ship alone until it is let go"] = function()
      local game = H.new_game()
      local x = game.player.x
      equal(H.count_sounds("charging", function()
         step(HOLD_DELAY - 1, true)
         equal(game.player.state, "moving")
         equal(game.player.dir, 1)
         near(game.player.x, x + (HOLD_DELAY - 1) * SPEED, "x before letting go")
         step(1)
      end), 0, "charge sounds")
      equal(#game.bullets, 1)
      near(game.player.vx, -Config.SPEEDS.normal.speed, "speed right after the turn")
   end,

   ["a press becomes a hold after the hold delay, and the charge sound starts then"] = function()
      local game = H.new_game()
      equal(H.count_sounds("charging", function() step(HOLD_DELAY - 1, true) end), 0, "sounds before the hold")
      equal(H.count_sounds("charging", function() step(1, true) end), 1, "sounds as the hold starts")
      equal(game.player.state, "charging")
      equal(H.count_sounds("charging", function() step(CHARGE - 1, true) end), 0, "sounds later on")
   end,

   ["letting go of an unfinished charge turns the ship, fires a normal shot and stops the sound"] = function()
      local game = H.new_game()
      local calls = H.record_sounds(function()
         hold_until(game, "charging")
         step(CHARGE // 2, true)
         equal(game.player.state, "charging")
         step(1)
      end)
      equal(H.count_calls(calls, "synth.sfx", "charging"), 1, "times the charge sound started")
      equal(H.count_calls(calls, "synth.stop", "charging"), 1, "times the charge sound was stopped")
      equal(game.player.state, "moving")
      equal(game.player.dir, -1)
      equal(game.bullets[1].kind, "normal")
   end,

   ["a tap that spans a bounce doesn't turn the ship again"] = function()
      local game = H.new_game()
      game.player.x = RIGHT - SPEED / 2
      step(1, true)
      equal(game.player.dir, -1, "direction after the bounce")
      step(1)
      equal(game.player.dir, -1, "direction after the tap")
      equal(#game.bullets, 1)
   end,

   ["the ship crosses the field at its speed, then turns"] = function()
      local game = H.new_game()
      game.player.x = LEFT
      local crossing = (RIGHT - LEFT) // SPEED
      step(crossing - 1)
      equal(game.player.dir, 1, "direction just before the far edge")
      step(3)
      equal(game.player.dir, -1, "direction after the far edge")
   end,

   ["holding slows the ship down"] = function()
      local game = H.new_game()
      hold_until(game, "charging")
      step(steps(Config.SPEEDS.charging.accel), true)
      near(game.player.vx, Config.SPEEDS.charging.speed)
      assert(game.player.vx < Config.SPEEDS.normal.speed, "no slower")
   end,

   ["releasing a full charge fires a charged shot, and the ship carries on its way"] = function()
      local game = H.new_game()
      hold_until(game, "charged")
      step(steps(Config.SPEEDS.normal.accel), true)
      equal(game.player.state, "charged")
      local x = 100
      game.player.x = x
      step(1)
      equal(game.player.state, "moving")
      equal(game.bullets[1].kind, "charged")
      equal(game.player.dir, 1)
      step(9)
      near(game.player.x, x + 10 * SPEED, "x after the shot")
   end,

   ["a bounce during a charge lasts"] = function()
      local game = H.new_game()
      hold_until(game, "charging")
      game.player.x = RIGHT
      step(1, true)
      equal(game.player.dir, -1, "direction after the bounce")
      hold_until(game, "charged")
      equal(game.player.dir, -1, "direction once charged")
      step(1)
      equal(game.bullets[1].kind, "charged")
      equal(game.player.dir, -1, "direction after the shot")
   end,

   ["a hold completes its charge, then burns out, then ends, each after its own time"] = function()
      local game = H.new_game()
      step(HOLD_DELAY, true)
      for _, stage in ipairs({
         {"charging", CHARGE, "charged"}, {"charged", BURNOUT_DELAY, "burnout"}, {"burnout", COOLDOWN, "moving"},
      }) do
         local state, duration, next_state = stage[1], stage[2], stage[3]
         equal(game.player.state, state)
         step(duration - 1, true)
         equal(game.player.state, state, "state just before the end of "..state)
         step(1, true)
         equal(game.player.state, next_state)
      end
   end,

   ["a burnout makes the ship faster"] = function()
      local game = H.new_game()
      hold_until(game, "burnout")
      step(steps(Config.SPEEDS.burnout.accel), true)
      equal(game.player.state, "burnout")
      near(math.abs(game.player.vx), Config.SPEEDS.burnout.speed)
      assert(math.abs(game.player.vx) > Config.SPEEDS.normal.speed, "no faster")
   end,

   ["nothing fires during or after burnout, until the next tap"] = function()
      for _, held_for in ipairs({1, COOLDOWN // 2, COOLDOWN - 1, COOLDOWN, COOLDOWN + 10}) do
         local game = H.new_game()
         hold_until(game, "burnout")
         step(held_for, true)
         step(COOLDOWN + 20 - held_for)
         equal(#game.bullets, 0, "shots after holding "..held_for.." steps into burnout")
         equal(game.player.state, "moving")
         step(1, true)
         step(1)
         equal(#game.bullets, 1, "shots after the next tap")
      end
   end,

   ["taps during burnout do nothing"] = function()
      local game = H.new_game()
      hold_until(game, "burnout")
      for _ = 1, 5 do
         game.player.x = 160 -- away from the edges, which would turn it
         local dir = game.player.dir
         step(1)
         step(2, true)
         equal(game.player.dir, dir)
      end
      equal(game.player.state, "burnout")
      equal(#game.bullets, 0)
   end,

   ["the ship can be hit during burnout"] = function()
      local game = H.new_game()
      hold_until(game, "burnout")
      Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
      step(1, true)
      equal(game.player.health, 2)
   end,

   ["the ship bounces off the edges"] = function()
      local game = H.new_game()
      equal(game.player.y, Config.PLAYER.y)
      game.player.x = RIGHT - SPEED / 2
      step(1)
      equal(game.player.dir, -1)
      equal(game.player.x, RIGHT)
      step(1)
      near(game.player.x, RIGHT - SPEED)
      game.player.x = LEFT + SPEED / 2
      step(1)
      equal(game.player.dir, 1)
      equal(game.player.x, LEFT)
      step(1)
      near(game.player.x, LEFT + SPEED)
   end,

   ["left alone, the ship never fires"] = function()
      local game = H.new_game()
      H.arm(game, {"rapid_fire"})
      for frame = 1, 600 do
         step(1)
         equal(#game.bullets, 0, "shots by frame "..frame)
      end
   end,

   ["every tap fires, however soon after the last shot"] = function()
      equal(shots_from_two_taps(2), 2)
      equal(shots_from_two_taps(2, {"piercing"}), 2)
      local game = H.new_game()
      poll(true, false, true, false)
      step_after_polls()
      equal(#game.bullets, 2, "shots from two taps in one game step")
      equal(game.player.dir, 1)
   end,

   ["a tap during a volley replaces the rest of it"] = function()
      local game = tap_with({"rapid_fire"})
      step(VOLLEY_INTERVAL - 1)
      step(1, true) -- the second shot
      step(1) -- the new volley's first
      equal(#game.bullets, 3, "shots as the second tap fires")
      step(4 * VOLLEY_INTERVAL)
      equal(#game.bullets, 5, "shots in the end")
   end,

   ["a volley doesn't outlive the next tap when rapid fire has run out"] = function()
      local game = tap_with({"rapid_fire"})
      H.set_time_left(game, "rapid_fire", 0)
      step(1, true)
      step(30)
      equal(#game.bullets, 2)
   end,

   ["a tap heats the cannons, and the heat fades"] = function()
      local game = H.new_game()
      equal(game.player.heat, 0)
      tap()
      near(game.player.heat, HEAT.per_tap - COOLING, "heat after a tap")
      step(5)
      near(game.player.heat, HEAT.per_tap - 6 * COOLING, "heat 5 frames later")
      step(steps(HEAT.per_tap / HEAT.cooling))
      equal(game.player.heat, 0, "heat in the end")
   end,

   ["a volley heats the cannons as much as one shot"] = function()
      local game = tap_with({"rapid_fire"})
      step(2 * VOLLEY_INTERVAL)
      equal(#game.bullets, 3)
      near(game.player.heat, HEAT.per_tap - (2 * VOLLEY_INTERVAL + 1) * COOLING)
   end,

   ["a charge cools the cannons, and its shot doesn't heat them"] = function()
      local game = H.new_game()
      local held_for = HOLD_DELAY + CHARGE
      local heat = (held_for + 10) * COOLING
      game.player.heat = heat
      step(held_for, true)
      near(game.player.heat, heat - held_for * COOLING, "heat after the hold")
      step(1)
      equal(game.bullets[1].kind, "charged")
      near(game.player.heat, heat - (held_for + 1) * COOLING, "heat after the charged shot")
   end,

   ["ten taps a second soon burn the ship out, and the last one still turns it and fires"] = function()
      local game = H.new_game()
      local p = game.player
      local taps, dir = 0, p.dir
      while p.state == "moving" and taps < 30 do
         dir, taps = p.dir, taps + 1
         local fired = H.count_sounds("shot", tap)
         equal(fired, 1, "shots of tap "..taps)
         if p.state == "moving" then step(4) end
      end
      equal(p.state, "burnout")
      assert(taps > 3, "burned out after "..taps.." taps")
      equal(p.dir, -dir, "direction after the last shot")
      assert(p.vx * dir < 0, "the ship did not turn")
   end,

   ["the tap that fills the heat burns the ship out, and none before it"] = function()
      for missing, state in pairs({[HEAT.per_tap + 1] = "moving", [HEAT.per_tap] = "burnout"}) do
         local game = H.new_game()
         step(1, true)
         game.player.heat = HEAT.limit - missing
         step(1)
         equal(game.player.state, state, "with room for "..missing)
      end
   end,

   ["two taps a second never burn the ship out"] = function()
      local game = H.new_game()
      for _ = 1, 40 do
         tap()
         step(28)
         equal(game.player.state, "moving")
      end
   end,

   ["too much heat burns the ship out for the cooldown and leaves none"] = function()
      local game = H.new_game()
      local half = COOLDOWN // 2
      game.player.heat = HEAT.limit - 1
      tap()
      equal(game.player.state, "burnout")
      step(half - 1)
      near(game.player.heat, HEAT.limit * (1 - half / 60 / Config.PLAYER.cooldown_duration), "heat halfway")
      step(COOLDOWN - half - 1)
      equal(game.player.state, "burnout")
      step(1)
      equal(game.player.state, "moving")
      equal(game.player.heat, 0)
   end,

   ["a charge held too long also leaves no heat"] = function()
      local game = H.new_game()
      local half = COOLDOWN // 2
      hold_until(game, "burnout")
      step(half, true)
      near(game.player.heat, HEAT.limit * (1 - half / 60 / Config.PLAYER.cooldown_duration), "heat halfway")
      step(COOLDOWN - half, true)
      equal(game.player.state, "moving")
      equal(game.player.heat, 0)
   end,

   ["too much heat burns the ship out from a short hold"] = function()
      local game = H.new_game()
      hold_until(game, "charging")
      game.player.heat = HEAT.limit - 1
      step(1)
      equal(game.player.state, "burnout")
      equal(#game.bullets, 1)
   end,

   ["too much heat stops a volley after its first shot"] = function()
      local game = H.new_game()
      H.arm(game, {"rapid_fire"})
      game.player.heat = HEAT.limit - 1
      tap()
      step(4 * VOLLEY_INTERVAL)
      equal(#game.bullets, 1)
   end,

   ["heat fades more slowly in slow motion"] = function()
      local game = H.new_game()
      game.player.heat = 50
      Player.update(game.player, {false}, 0.5 / 60)
      near(game.player.heat, 50 - COOLING / 2)
   end,

   ["the ship comes back without heat"] = function()
      local game = H.new_game()
      game.player.heat = 80
      Player.exit(game.player)
      step(steps(Config.PLAYER.exit_duration))
      equal(game.player.state, "pre_entry")
      equal(game.player.heat, 0)
   end,

   ["with rapid fire, a tap fires three shots, evenly apart"] = function()
      local game = tap_with({"rapid_fire"})
      for shots = 1, 2 do
         step(VOLLEY_INTERVAL - 1)
         equal(#game.bullets, shots, "shots just before the next")
         step(1)
         equal(#game.bullets, shots + 1, "shots after "..shots.." intervals")
      end
      step(4 * VOLLEY_INTERVAL)
      equal(#game.bullets, 3, "shots in the end")
   end,

   ["each shot of a volley leaves from where the ship is"] = function()
      local game = tap_with({"rapid_fire"})
      for shot = 2, 3 do
         step(VOLLEY_INTERVAL - 1)
         local x = game.player.x
         step(1)
         equal(game.bullets[shot].x, x, "shot "..shot)
      end
      assert(game.bullets[2].x < game.bullets[1].x, "the ship had not moved")
   end,

   ["with rapid fire and piercing, all three shots pierce"] = function()
      local game = tap_with({"rapid_fire", "piercing"})
      H.set_time_left(game, "piercing", 2) -- running out doesn't change a volley
      step(2 * VOLLEY_INTERVAL)
      equal(#game.bullets, 3)
      for shot = 1, 3 do equal(game.bullets[shot].pierce, 2, "enemies shot "..shot.." goes through") end
   end,

   ["rapid fire leaves charged shots alone"] = function()
      local game = H.new_game()
      H.arm(game, {"rapid_fire"})
      hold_until(game, "charged")
      step(4 * VOLLEY_INTERVAL)
      equal(#game.bullets, 1)
      equal(game.bullets[1].kind, "charged")
   end,

   ["burnout stops a volley"] = function()
      local game = tap_with({"rapid_fire"})
      step(1, true)
      game.player.timers.hold = 1 / 60
      step(1, true)
      game.player.timers.charge = 1 / 60
      step(1, true)
      game.player.timers.burnout = 1 / 60
      step(1, true)
      equal(game.player.state, "burnout")
      step(20, true)
      equal(#game.bullets, 1)
   end,

   ["leaving the field stops a volley"] = function()
      local game = tap_with({"rapid_fire"})
      Player.exit(game.player)
      step(30)
      equal(#game.bullets, 1)
   end,

   ["dying stops a volley"] = function()
      local game = tap_with({"rapid_fire"})
      game.player.health = 1
      local shot = Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
      step(1)
      equal(shot.dead, true)
      H.step_until(function() return State.next_scene end)
      equal(State.next_scene, "game_over")
      equal(#game.bullets, 1)
   end,

   ["a tap between two game steps still turns the ship and fires"] = function()
      local game = H.new_game()
      poll(true, false)
      step_after_polls()
      equal(game.player.dir, -1)
      equal(#game.bullets, 1)
      equal(game.player.state, "moving")
      step_after_polls()
      equal(#game.bullets, 1, "shots a step later")
      equal(game.player.dir, -1, "direction a step later")
   end,

   ["letting go and pressing again between two game steps is a tap"] = function()
      local game = H.new_game()
      poll(true)
      step_after_polls()
      poll(false, true)
      step_after_polls()
      equal(game.player.dir, -1)
      equal(#game.bullets, 1)
      for _ = 2, HOLD_DELAY do
         poll(true)
         step_after_polls()
      end
      equal(game.player.state, "charging")
   end,

   ["a button held over many game steps is one press"] = function()
      local game = H.new_game()
      poll(true, true)
      for _ = 2, HOLD_DELAY do step_after_polls() end
      equal(game.player.state, "moving")
      poll(true)
      step_after_polls()
      equal(game.player.state, "charging")
      equal(game.player.dir, 1)
      equal(#game.bullets, 0)
   end,

   ["a tap fires right after a charged shot"] = function()
      local game = H.new_game()
      hold_until(game, "charged")
      step(1)
      tap()
      equal(#game.bullets, 2)
      equal(game.bullets[2].kind, "normal")
   end,

   ["the ship knows when a tap would fire"] = function()
      local game = H.new_game()
      local p = game.player
      equal(Player.can_fire(p), true, "ready")
      tap()
      equal(Player.can_fire(p), true, "right after a shot")
      hold_until(game, "charged")
      step(BURNOUT_DELAY - 1, true)
      equal(Player.can_fire(p), true, "charged")
      step(1, true)
      equal(Player.can_fire(p), false, "burnout")
      step(COOLDOWN - 1, true)
      equal(Player.can_fire(p), false, "end of burnout")
      step(1, true)
      equal(Player.can_fire(p), true, "after burnout")
   end,

   ["powerups change the shot"] = function()
      local game = H.new_game()
      H.arm(game, {"rapid_fire", "piercing"})
      step(1, true)
      step(1)
      equal(game.bullets[1].kind, "piercing")
   end,

   ["a cue plays once, when the charge completes"] = function()
      H.new_game()
      step(HOLD_DELAY, true)
      equal(H.count_sounds("charge_ready", function() step(CHARGE - 1, true) end), 0, "cues while charging")
      equal(H.count_sounds("charge_ready", function() step(1, true) end), 1, "cues on completion")
      equal(H.count_sounds("charge_ready", function() step(200, true) end), 0, "cues while holding on")
   end,

   ["a tap or a charged release plays no charge cue"] = function()
      local game = H.new_game()
      equal(H.count_sounds("charge_ready", function()
         hold_until(game, "charging")
         step(CHARGE)
      end), 0, "cues for a tap")
      hold_until(game, "charged")
      equal(H.count_sounds("charge_ready", function() step(60) end), 0, "cues for a charged release")
   end,

   ["the hitbox stays the same while charging"] = function()
      local game = H.new_game()
      hold_until(game, "charging")
      H.assert_hitbox(game, "charging")
   end,
}
