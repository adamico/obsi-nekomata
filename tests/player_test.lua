local Bullet = require("src.bullet")
local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local Input = require("src.input")
local Player = require("src.player")
local H = require("tests.helper")
local Audio = require("src.audio")
local equal, near, step = H.equal, H.near, H.step

-- Counts how often a sound starts while `run` plays.
local function count_plays(name, run)
   local play, count = Audio.play, 0
   H.with_patched(Audio, {
      play = function(played)
         if played == name then count = count + 1 end
         return play(played)
      end,
   }, run)
   return count
end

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
      equal(count_plays("charging", function()
         step(8, true)
         equal(game.player.state, "moving")
         equal(game.player.dir, 1)
         near(game.player.x, x + 8 * 2.5, "x before letting go")
         step(1)
      end), 0, "charge sounds")
      equal(#game.bullets, 1)
      near(game.player.vx, -150, "speed right after the turn")
   end,

   ["a press becomes a hold after 9 frames, and the charge sound starts then"] = function()
      local game = H.new_game()
      equal(count_plays("charging", function() step(8, true) end), 0, "sounds before the hold")
      equal(count_plays("charging", function() step(1, true) end), 1, "sounds as the hold starts")
      equal(game.player.state, "charging")
      equal(count_plays("charging", function() step(50, true) end), 0, "sounds later on")
   end,

   ["letting go of an unfinished charge turns the ship, fires a normal shot and stops the sound"] = function()
      local game = H.new_game()
      step(30, true)
      equal(game.player.state, "charging")
      local stops = 0
      local charge = State.charge_sound
      H.with_patched(synth, {
         stop = function(id) if id == charge then stops = stops + 1 end end,
      }, function() step(1) end)
      assert(stops > 0, "the charge sound was not stopped")
      equal(game.player.state, "moving")
      equal(game.player.dir, -1)
      equal(game.bullets[1].kind, "normal")
   end,

   ["a tap that spans a bounce doesn't turn the ship again"] = function()
      local game = H.new_game()
      game.player.x = 310
      step(5, true)
      equal(game.player.dir, -1, "direction after the bounce")
      step(1)
      equal(game.player.dir, -1, "direction after the tap")
      equal(#game.bullets, 1)
   end,

   ["the ship crosses the field in about two seconds"] = function()
      local game = H.new_game()
      game.player.x = 5
      step(123)
      equal(game.player.dir, 1, "direction just before the far edge")
      step(2)
      equal(game.player.dir, -1, "direction after the far edge")
   end,

   ["holding slows the ship down"] = function()
      local game = H.new_game()
      step(30, true)
      near(game.player.vx, 30)
   end,

   ["releasing a full charge fires a charged shot, and the ship carries on its way"] = function()
      local game = H.new_game()
      step(90, true)
      equal(game.player.state, "charged")
      local x = game.player.x
      step(1)
      equal(game.player.state, "moving")
      equal(game.bullets[1].kind, "charged")
      equal(game.player.dir, 1)
      step(9)
      near(game.player.x, x + 10 * 2.5, "x after the shot")
   end,

   ["a bounce during a charge lasts"] = function()
      local game = H.new_game()
      game.player.x = 312
      step(60, true)
      equal(game.player.dir, -1, "direction after the bounce")
      step(20, true)
      equal(game.player.state, "charged")
      equal(game.player.dir, -1, "direction once charged")
      step(1)
      equal(game.bullets[1].kind, "charged")
      equal(game.player.dir, -1, "direction after the shot")
   end,

   ["a hold completes its charge after 60 frames and burns out after 120"] = function()
      local game = H.new_game()
      step(9, true) -- the press becomes a hold
      step(59, true)
      equal(game.player.state, "charging")
      step(1, true)
      equal(game.player.state, "charged")
      step(59, true)
      equal(game.player.state, "charged")
      step(1, true)
      equal(game.player.state, "burnout")
      step(5, true)
      near(math.abs(game.player.vx), 300)
      step(54, true)
      equal(game.player.state, "burnout")
      step(1, true)
      equal(game.player.state, "moving")
   end,

   ["nothing fires during or after burnout, until the next tap"] = function()
      for _, held_for in ipairs({130, 150, 188, 189, 200}) do
         local game = H.new_game()
         step(held_for, true)
         step(200 - held_for + 10)
         equal(#game.bullets, 0, "shots after holding "..held_for.." frames")
         equal(game.player.state, "moving")
         step(1, true)
         step(1)
         equal(#game.bullets, 1, "shots after the next tap")
      end
   end,

   ["taps during burnout do nothing"] = function()
      local game = H.new_game()
      step(134, true)
      game.player.x = 160 -- away from the edges, which would turn it
      for _ = 1, 5 do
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
      step(134, true)
      equal(game.player.state, "burnout")
      Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
      step(1, true)
      equal(game.player.health, 2)
   end,

   ["the ship bounces off the edges"] = function()
      local game = H.new_game()
      equal(game.player.y, Config.PLAYER.y)
      game.player.x = 310
      step(3)
      equal(game.player.dir, -1)
      equal(game.player.x, 314 - 2.5)
      game.player.x = 9
      step(3)
      equal(game.player.dir, 1)
      equal(game.player.x, 5 + 2.5)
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
      step(4)
      step(1, true) -- the second shot
      step(1) -- the new volley's first
      equal(#game.bullets, 3, "shots as the second tap fires")
      step(30)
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
      near(game.player.heat, 14.4, "heat after a tap")
      step(5)
      near(game.player.heat, 11.4, "heat 5 frames later")
      step(20)
      equal(game.player.heat, 0, "heat in the end")
   end,

   ["a volley heats the cannons as much as one shot"] = function()
      local game = tap_with({"rapid_fire"})
      step(10)
      equal(#game.bullets, 3)
      near(game.player.heat, 15 - 11 * 0.6)
   end,

   ["a charge cools the cannons, and its shot doesn't heat them"] = function()
      local game = H.new_game()
      game.player.heat = 60
      step(71, true)
      near(game.player.heat, 60 - 71 * 0.6, "heat after the hold")
      step(1)
      equal(game.bullets[1].kind, "charged")
      near(game.player.heat, 60 - 72 * 0.6, "heat after the charged shot")
   end,

   ["ten taps a second burn the ship out at the 9th shot"] = function()
      local game = H.new_game()
      for shot = 1, 8 do
         tap()
         equal(game.player.state, "moving", "state after shot "..shot)
         step(4)
      end
      local dir = game.player.dir
      tap()
      equal(game.player.state, "burnout")
      equal(game.player.dir, -dir, "direction after the last shot")
      assert(game.player.vx * dir < 0, "the ship did not turn")
   end,

   ["two taps a second never burn the ship out"] = function()
      local game = H.new_game()
      for _ = 1, 40 do
         tap()
         step(28)
         equal(game.player.state, "moving")
      end
   end,

   ["too much heat burns the ship out for 60 frames and leaves none"] = function()
      local game = H.new_game()
      game.player.heat = 95
      tap()
      equal(game.player.state, "burnout")
      step(29)
      near(game.player.heat, 50, "heat halfway")
      step(29)
      equal(game.player.state, "burnout")
      step(1)
      equal(game.player.state, "moving")
      equal(game.player.heat, 0)
   end,

   ["a charge held too long also leaves no heat"] = function()
      local game = H.new_game()
      step(129, true)
      equal(game.player.state, "burnout")
      step(30, true)
      near(game.player.heat, 50, "heat halfway")
      step(30, true)
      equal(game.player.state, "moving")
      equal(game.player.heat, 0)
   end,

   ["too much heat burns the ship out from a short hold"] = function()
      local game = H.new_game()
      step(30, true)
      game.player.heat = 95
      step(1)
      equal(game.player.state, "burnout")
      equal(#game.bullets, 1)
   end,

   ["too much heat stops a volley after its first shot"] = function()
      local game = H.new_game()
      H.arm(game, {"rapid_fire"})
      game.player.heat = 95
      tap()
      step(30)
      equal(#game.bullets, 1)
   end,

   ["heat fades more slowly in slow motion"] = function()
      local game = H.new_game()
      game.player.heat = 50
      Player.update(game.player, {false}, 0.5 / 60)
      near(game.player.heat, 49.7)
   end,

   ["the ship comes back without heat"] = function()
      local game = H.new_game()
      game.player.heat = 80
      Player.exit(game.player)
      step(30)
      equal(game.player.state, "pre_entry")
      equal(game.player.heat, 0)
   end,

   ["with rapid fire, a tap fires three shots 5 frames apart"] = function()
      local game = tap_with({"rapid_fire"})
      step(4)
      equal(#game.bullets, 1, "shots after 4 frames")
      step(1)
      equal(#game.bullets, 2, "shots after 5 frames")
      step(4)
      equal(#game.bullets, 2, "shots after 9 frames")
      step(1)
      equal(#game.bullets, 3, "shots after 10 frames")
      step(30)
      equal(#game.bullets, 3, "shots in the end")
   end,

   ["each shot of a volley leaves from where the ship is"] = function()
      local game = tap_with({"rapid_fire"})
      for shot = 2, 3 do
         step(4)
         local x = game.player.x
         step(1)
         equal(game.bullets[shot].x, x, "shot "..shot)
      end
      assert(game.bullets[2].x < game.bullets[1].x, "the ship had not moved")
   end,

   ["with rapid fire and piercing, all three shots pierce"] = function()
      local game = tap_with({"rapid_fire", "piercing"})
      H.set_time_left(game, "piercing", 2) -- running out doesn't change a volley
      step(10)
      equal(#game.bullets, 3)
      for shot = 1, 3 do equal(game.bullets[shot].pierce, 2, "enemies shot "..shot.." goes through") end
   end,

   ["rapid fire leaves charged shots alone"] = function()
      local game = H.new_game()
      H.arm(game, {"rapid_fire"})
      step(71, true)
      step(30)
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
      equal(State.next_scene, "game_over")
      equal(shot.dead, true)
      step(60)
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
      for _ = 1, 8 do
         poll(true)
         step_after_polls()
      end
      equal(game.player.state, "charging")
   end,

   ["a button held over many game steps is one press"] = function()
      local game = H.new_game()
      poll(true, true)
      for _ = 1, 8 do step_after_polls() end
      poll(true)
      step_after_polls()
      equal(game.player.state, "charging")
      equal(game.player.dir, 1)
      equal(#game.bullets, 0)
   end,

   ["a tap fires right after a charged shot"] = function()
      local game = H.new_game()
      step(71, true)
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
      step(128, true)
      equal(Player.can_fire(p), true, "charged")
      step(1, true)
      equal(Player.can_fire(p), false, "burnout")
      step(59, true)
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
      equal(count_plays("charge_ready", function() step(68, true) end), 0, "cues while charging")
      equal(count_plays("charge_ready", function() step(1, true) end), 1, "cues on completion")
      equal(count_plays("charge_ready", function() step(200, true) end), 0, "cues while holding on")
   end,

   ["a tap or a charged release plays no charge cue"] = function()
      H.new_game()
      equal(count_plays("charge_ready", function()
         step(30, true)
         step(30)
      end), 0, "cues for a tap")
      step(71, true)
      equal(count_plays("charge_ready", function() step(60) end), 0, "cues for a charged release")
   end,

   ["the hitbox stays the same while charging"] = function()
      local game = H.new_game()
      step(30, true)
      equal(game.player.state, "charging")
      H.assert_hitbox(game, "charging")
   end,
}
