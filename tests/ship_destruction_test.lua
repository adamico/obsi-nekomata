local Audio = require("src.audio")
local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local Difficulty = require("src.difficulty")
local GameOver = require("src.scenes.game_over")
local GamePlay = require("src.scenes.game_play")
local Player = require("src.player")
local Powerup = require("src.powerup")
local SlowMotion = require("src.slow_motion")
local H = require("tests.helper")
local equal, near, step, lose_ship = H.equal, H.near, H.step, H.lose_ship

local SHIP_BREAKUP_STEPS = H.steps(Config.SHIP_DESTRUCTION.duration)
local SLOWED = Config.SLOW_MOTIONS.ship_destroyed.slowest
---@type number pixels in one step, without slow motion
local SHOT_SPEED = Config.BULLETS.normal.speed / 60

---@return DrawCall[]
local function ship_draws()
   return H.drawn({sprite = "ship"})
end

return {
   ["the game over screen comes when the ship's destruction is over"] = function()
      lose_ship(H.new_game())
      equal(State.game.state, "ship_destroyed")
      step(SHIP_BREAKUP_STEPS - 1)
      equal(State.next_scene, nil, "scene before the end")
      step(1)
      equal(State.next_scene, "game_over")
   end,

   ["everything on the field moves slowly until the end"] = function()
      local game = H.new_game()
      lose_ship(game)
      local enemy = H.place("k", "diving", 40, 0)
      local shot = Bullet.spawn(250, 20, "normal", "enemy")
      local powerup = Powerup.spawn(20, 100, "health")
      Combat.shockwave(100, 100, 200)
      assert(SLOWED > 0 and SLOWED < 0.5, "slowed to "..SLOWED)
      local dive, growth = Difficulty.value("dive_speed", 1) / 60, Config.SHOCKWAVES.growth / 60
      for i = 1, SHIP_BREAKUP_STEPS do
         step(1)
         near(shot.y, 20 + SHOT_SPEED * SLOWED * i, "shot in step "..i)
         near(enemy.y, dive * SLOWED * i, "enemy in step "..i)
         near(game.shockwaves[#game.shockwaves].size, growth * SLOWED * i, "shockwave in step "..i)
      end
      near(powerup.y, 100 - Config.POWERUP_DROP.rise_speed / 60 * SHIP_BREAKUP_STEPS * SLOWED, "powerup")
   end,

   ["a slow motion that is already running gives way to the destruction's"] = function()
      for _, name in ipairs({"charged_impact", "boss_death", "wave_clear"}) do
         local game = H.new_game()
         SlowMotion.trigger(game, name)
         step(2)
         lose_ship(game)
         local shot = Bullet.spawn(250, 20, "normal", "enemy")
         step(SHIP_BREAKUP_STEPS)
         near(shot.y, 20 + SHOT_SPEED * SLOWED * SHIP_BREAKUP_STEPS, name)
      end
   end,

   ["a new run after the destruction starts at full speed"] = function()
      lose_ship(H.new_game())
      step(SHIP_BREAKUP_STEPS)
      GamePlay.enter()
      local shot = Bullet.spawn(250, 20, "normal", "enemy")
      step(1)
      near(shot.y, 20 + SHOT_SPEED)
   end,

   ["nothing is hit, collected or scored during the destruction"] = function()
      local game = H.new_game()
      local p = game.player
      game.combo = 5
      game.timers.combo = 0.5
      lose_ship(game)
      local enemy = H.place("p", "waiting", 60, 100)
      Bullet.spawn(60, 100, "piercing", "player").vy = 0
      Bullet.spawn(100, -20, "normal", "player")
      Bullet.spawn(p.x, p.y, "normal", "enemy").vy = 0
      Combat.shockwave(60, 100, 40)
      H.place("k", "waiting", p.x, p.y)
      local powerup = Powerup.spawn(p.x, p.y, "health")
      local score = game.score
      step(SHIP_BREAKUP_STEPS)
      equal(enemy.health, 1, "the enemy's health")
      equal(#game.enemies, 2, "enemies")
      equal(powerup.dead, nil, "the powerup")
      equal(p.health, 0, "the ship's health")
      equal(game.score, score, "score")
      equal(game.combo, 5, "combo")
   end,

   ["a powerup reached in the step of the last hit doesn't bring the ship back"] = function()
      local game = H.new_game()
      Powerup.spawn(game.player.x, game.player.y, "health")
      lose_ship(game)
      equal(game.player.health, 0)
      equal(game.score, 0)
      equal(game.state, "ship_destroyed")
   end,

   ["two shots in one step destroy the ship once"] = function()
      local game = H.new_game()
      Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
      lose_ship(game)
      equal(game.player.health, 0)
      equal(#ship_draws(), 9, "pieces")
   end,

   ["enemies don't attack during the destruction"] = function()
      for _, kind in ipairs({"p", "P", "k", "a", "B"}) do
         for behavior_step = 1, kind == "B" and 3 or 2 do
            local game = H.new_game()
            lose_ship(game)
            local e = H.place(kind, "active", 60, 60)
            e.step = behavior_step
            e.warned = true
            e.stored = kind == "a" and 2 or 0
            step(SHIP_BREAKUP_STEPS)
            equal(H.count_shots(game, "enemy"), 0, "shots of "..kind.." in step "..behavior_step)
            equal(#game.enemies, 1, "enemies with "..kind)
            equal(e.state, "active", kind)
         end
      end
   end,

   ["the wave stands still during the destruction"] = function()
      local game = H.new_game()
      lose_ship(game)
      game.spawn_queue = {{kind = "p", row = 0, col = 0, entry = "from_top", timers = {delay = 0.01}}}
      step(SHIP_BREAKUP_STEPS)
      equal(#game.enemies, 0, "enemies")
      equal(game.wave, 1)
      equal(game.state, "over")
   end,

   ["the formation keeps swaying"] = function()
      local game = H.new_game()
      game.formation_ready = true
      local e = H.place("p", "active", 60, 60)
      lose_ship(game)
      local x = e.x
      step(SHIP_BREAKUP_STEPS)
      assert(math.abs(e.x - x) > 0.5, "the enemy stands still")
   end,

   ["the button does nothing"] = function()
      local game = H.new_game()
      lose_ship(game)
      local x, dir = game.player.x, game.player.dir
      for _ = 1, 4 do
         step(3, true)
         step(3)
      end
      step(42, true)
      equal(game.player.x, x)
      equal(game.player.dir, dir)
      equal(H.count_shots(game, "player"), 0, "shots")
      equal(State.charge_sound, nil, "charge sound")
   end,

   ["a last hit that also kills the last enemy leads to game over"] = function()
      for _, wave in ipairs({1, 10}) do
         local game = H.new_game(wave)
         game.formation_ready, game.spawn_queue = true, {}
         game.player.health = 1
         H.place("k", "diving", game.player.x, game.player.y)
         step(1)
         equal(#game.enemies, 0, "enemies")
         equal(game.state, "ship_destroyed")
         step(SHIP_BREAKUP_STEPS)
         equal(State.next_scene, "game_over")
         equal(State.records.max_wave, 1, "unlocked wave")
      end
   end,

   ["nothing can hit a ship that leaves after a wave, nor its shield"] = function()
      for _, powerups in ipairs({{}, {"shield"}}) do
         local game = H.new_game()
         game.player.health = 1
         game.spawn_queue = {}
         step(2)
         equal(game.player.state, "exiting")
         H.arm(game, powerups)
         Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
         Combat.shockwave(game.player.x, game.player.y, 40)
         H.place("k", "diving", game.player.x, game.player.y)
         step(20)
         equal(game.player.health, 1, "health")
         equal(game.shield ~= nil, #powerups > 0, "a shield")
         equal(game.state, "transition")
         equal(State.next_scene, nil)
      end
   end,

   ["the ship breaks into 9 fading pieces of its own frame, and isn't drawn whole"] = function()
      local game = H.new_game()
      H.arm(game, {"piercing"})
      step(60)
      step(20, true)
      equal(game.player.state, "charging")
      lose_ship(game, true)
      local alpha = 1
      for i = 0, SHIP_BREAKUP_STEPS do
         local draws = ship_draws()
         equal(#draws, 9, "pieces in step "..i)
         for _, piece in ipairs(draws) do
            equal(piece.w * piece.h, 40, "pixels of a piece")
            equal(piece.frame, 7, "frame")
            assert(piece.alpha < alpha, "too solid in step "..i)
         end
         alpha = draws[1].alpha
         if i < SHIP_BREAKUP_STEPS then step(1) end
      end
   end,

   ["translucent bursts grow and fade where the ship was"] = function()
      local game = H.new_game()
      lose_ship(game)
      game.shockwaves, game.shake = {}, nil
      ---@return DrawCall[]
      local function bursts()
         return H.drawn({
            call = "circ_fill", x = math.floor(game.player.x), y = game.player.y,
         })
      end
      local first = bursts()
      assert(#first > 0, "no burst")
      step(10)
      local later = bursts()
      equal(#later, #first, "circles")
      for i, circle in ipairs(later) do
         assert(circle.r > first[i].r, "a burst that doesn't grow")
         assert(circle.alpha < first[i].alpha and first[i].alpha < 1, "a burst that doesn't fade")
      end
      step(SHIP_BREAKUP_STEPS - 10)
      equal(#bursts(), 0, "bursts left")
   end,

   ["the charge and its sound stop at once"] = function()
      local game = H.new_game()
      step(20, true)
      assert(State.charge_sound, "no charge sound")
      local calls = H.record_sounds(function() lose_ship(game, true) end)
      equal(H.count_calls(calls, "synth.stop"), 1, "sounds stopped")
      equal(State.charge_sound, nil)
      equal(#H.matching(H.record_draws(function() Player.draw_fx(game.player) end), {}), 0, "effects")
   end,

   ["the last hit stops the music, and only the explosion sounds until the game over screen"] = function()
      local game = H.start_wave(3)
      H.step_until(function() return game.player.state == "moving" end)
      game.enemies, game.player.x = {}, 80
      local latecomer = H.place("p", "entering", 80, 60)
      latecomer.y = 40
      local calls = H.record_sounds(function()
         lose_ship(game)
         step(SHIP_BREAKUP_STEPS)
      end)
      equal(latecomer.state, "waiting", "the Enemy that flew in")
      equal(H.sound_names(calls), "ship_explosion", "sounds")
      equal(#H.matching(calls, {call = "song.play"}), 0, "music")
      H.near(H.matching(calls, {name = "ship_explosion"})[1].pan, -0.25, "its place")
      equal(State.song, nil, "the Song")
      equal(State.next_scene, "game_over")
   end,

   ["the last hit also silences a wave clear Jingle that plays on into the next Wave"] = function()
      local game = H.new_game()
      Audio.play_jingle("wave_clear")
      lose_ship(game)
      equal(H.is_jingle_over(), true)
   end,

   ["the score is saved at the last hit, once"] = function()
      local saves = 0
      H.with_patched(neko, {save = function() saves = saves + 1 end}, function()
         local game = H.new_game()
         game.score = 700
         lose_ship(game)
         equal(State.records.scores[1], 700, "best score")
         equal(saves, 1, "saves at the last hit")
         step(SHIP_BREAKUP_STEPS)
         GameOver.enter()
         equal(saves, 1, "saves in the end")
         equal(State.records.scores[2], 0, "second score")
         equal(State.end_screen.rank, 1)
      end)
   end,

   ["points made in the step of the last hit are saved"] = function()
      local game = H.new_game()
      game.player.health = 1
      Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
      local e = H.place("p", "waiting", 60, 100)
      Bullet.spawn(e.x, e.y, "normal", "player")
      step(1)
      equal(game.score, Config.ENEMIES.p.score)
      equal(State.records.scores[1], game.score)
   end,
}
