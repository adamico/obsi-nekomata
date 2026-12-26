local Audio = require("src.audio")
local Bullet = require("src.bullet")
local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local GameOver = require("src.scenes.game_over")
local Leaderboard = require("src.leaderboard")
local Powerup = require("src.powerup")
local Score = require("src.score")
local Title = require("src.scenes.title")
local H = require("tests.helper")
local equal, step = H.equal, H.step

-- Loads the records while the engine's load does what `engine_load` does.
local function load_save(engine_load)
   local records
   H.with_patched(neko, {load = engine_load}, function() records = Leaderboard.load() end)
   return records
end

---@return DrawCall[] messages the texts over the field, from top to bottom
local function field_messages()
   local messages = {}
   for _, call in ipairs(H.record_draws(GamePlay.draw)) do
      if call.text and call.x >= 0 and call.x < Config.FIELD.width then messages[#messages + 1] = call end
   end
   table.sort(messages, function(a, b) return a.y < b.y end)
   return messages
end

---@param play fun(playing: fun(): string?, string?) `playing` returns the recording and the Song that play
local function follow_music(play)
   local recording, song_playing
   local function start(name) recording = name end
   H.record_sounds(function()
      local play_song, stop_song = song.play, song.stop
      H.with_patched(music, {
         play = start, loop = start, stop = function() recording = nil end,
      }, function()
         H.with_patched(song, {
            play = function(handle, row)
               song_playing = State.song.name
               return play_song(handle, row)
            end,
            stop = function(handle)
               song_playing = nil
               return stop_song(handle)
            end,
         }, function() play(function() return recording, song_playing end) end)
      end)
   end)
end

return {
   ["a run starts with a pause, then the first wave"] = function()
      H.new_game()
      GamePlay.enter()
      local game = State.game
      equal(game.state, "run_start")
      step(119)
      equal(game.state, "run_start")
      step(1)
      equal(game.state, "combat")
      equal(game.wave, 1)
      step(150)
      equal(game.formation_ready, true)
      equal(game.player.state, "moving")
   end,

   ["clearing a wave pays a bonus and unlocks the next one"] = function()
      local game = H.new_game(2)
      H.kill_everything(game)
      equal(game.state, "transition")
      assert(game.score > 0)
      equal(State.records.max_wave, 3)
      step(121)
      equal(game.wave, 3)
   end,

   ["health carries over to the next wave"] = function()
      local game = H.new_game(1)
      game.player.health = 1
      H.kill_everything(game)
      step(121)
      equal(game.wave, 2)
      equal(game.player.health, 1)
   end,

   ["powerups carry over to the next wave, and wait for the ship to be back"] = function()
      for _, wave in ipairs({1, 10}) do
         local game = H.new_game(wave)
         H.arm(game, {"rapid_fire", "piercing", "shield"})
         step(99)
         H.kill_everything(game)
         H.step_until(function() return game.player.state == "pacifist" end)
         equal(game.wave, wave + 1)
         step(29)
         equal(game.player.state, "pacifist")
         H.near(Powerup.time_left(game, "rapid_fire"), 200 / 60, "rapid fire after wave "..wave)
         H.near(Powerup.time_left(game, "piercing"), 140 / 60, "piercing after wave "..wave)
         H.near(Powerup.time_left(game, "shield"), 260 / 60, "shield after wave "..wave)
         step(10)
         H.near(Powerup.time_left(game, "rapid_fire"), 190 / 60, "rapid fire once the ship is back")
         H.near(Powerup.time_left(game, "piercing"), 130 / 60, "piercing once the ship is back")
         H.near(Powerup.time_left(game, "shield"), 250 / 60, "shield once the ship is back")
      end
   end,

   ["a new run starts without powerups"] = function()
      H.arm(H.new_game(), {"rapid_fire", "piercing", "shield"})
      GamePlay.enter()
      for _, kind in ipairs({"rapid_fire", "piercing", "shield"}) do
         equal(Powerup.time_left(State.game, kind), 0, kind)
      end
   end,

   ["beating the boss starts a celebration, then the next cycle"] = function()
      local game = H.new_game(10)
      H.kill_everything(game)
      equal(game.state, "boss_defeated")
      local steps = math.ceil(Config.CELEBRATION_DURATION * 60)
      step(steps - 1)
      equal(game.wave, 10, "wave during the celebration")
      step(1)
      equal(game.state, "combat")
      equal(game.wave, 11)
      equal(State.next_scene, nil)
      H.step_until(function() return game.player.state == "moving" end)
      local rows = {0, 0, 0, 0, 0}
      for _, e in ipairs(game.enemies) do
         equal(e.kind, "p")
         rows[e.row + 1] += 1
      end
      equal(table.concat(rows, " "), "3 4 4 4 3", "enemies in each row")
   end,

   ["the fireworks end when the next cycle starts"] = function()
      local game = H.new_game(10)
      local fireworks = 0
      H.with_patched(Audio, {
         play = function(name) if name == "firework" then fireworks = fireworks + 1 end end,
      }, function()
         H.kill_everything(game)
         H.step_until(function() return game.state == "combat" end)
         assert(fireworks > 0, "no firework during the celebration")
         fireworks = 0
         H.step_until(function() return game.player.state == "moving" end)
         step(300)
      end)
      equal(game.wave, 11)
      equal(fireworks, 0, "fireworks in the next cycle")
   end,

   ["the victory music has ended when the next cycle starts"] = function()
      follow_music(function(playing)
         local game = H.new_game(10)
         H.kill_everything(game)
         equal(playing(), "victory_intro", "music of the celebration")
         H.step_until(function() return game.state == "combat" end)
         local recording, song_name = playing()
         equal(recording, nil, "recording as the formation flies in")
         equal(song_name, "combat_1", "Song as the formation flies in")
         equal(State.song.section, "quiet", "section as the formation flies in")
         H.step_until(function() return game.player.state == "moving" end)
         recording, song_name = playing()
         equal(recording, nil, "recording during the fight")
         equal(song_name, "combat_1", "Song of the fight")
         equal(State.song.section, "waves_1", "section of the fight")
      end)
   end,

   ["the start of a wave doesn't cut off the get ready and wave clear music"] = function()
      follow_music(function(playing)
         local game = H.start_wave(1)
         step(1)
         equal(game.state, "combat")
         equal(playing(), "get_ready")
         H.set_song_clock(0, 0)
         H.kill_everything(game)
         H.set_song_clock(0, 4)
         H.step_until(function() return game.wave == 2 end)
         local recording, song_name = playing()
         equal(recording, "wave_clear")
         equal(song_name, "combat_1")
      end)
   end,

   ["health, score and best combo carry over into the next cycle"] = function()
      local game = H.new_game(10)
      game.player.health, game.score, game.best_combo = 2, 1234, 7
      game.wave_time = 200 -- too slow for a bonus
      H.kill_everything(game)
      H.step_until(function() return game.wave == 11 and game.player.state == "moving" end)
      equal(game.player.health, 2)
      equal(game.score, 1234)
      equal(game.best_combo, 7)
   end,

   ["nothing is left on the field when the boss is beaten"] = function()
      local game = H.new_game(10)
      Bullet.spawn(20, 100, "normal", "enemy")
      Powerup.spawn(20, 100, "health")
      H.kill_everything(game)
      equal(#game.bullets, 0, "shots")
      equal(#game.powerups, 0, "powerups")
   end,

   ["clearing a wave or beating the boss stops a volley"] = function()
      for wave, state in pairs({[1] = "transition", [10] = "boss_defeated"}) do
         local game = H.new_game(wave)
         Powerup.apply(game, "rapid_fire")
         step(1, true)
         step(1)
         equal(#game.bullets, 1, "shots before the end of wave "..wave)
         H.kill_everything(game)
         equal(game.state, state)
         step(30)
         equal(#game.bullets, 0, "shots after wave "..wave)
      end
   end,

   ["the second cycle ends with a tougher boss, and a third follows"] = function()
      local game = H.new_game(19)
      H.kill_everything(game)
      equal(game.state, "transition")
      local calls = H.record_sounds(function()
         H.step_until(function() return game.wave == 20 and game.player.state == "moving" end)
      end)
      equal(H.count_calls(calls, "music.loop", "boss"), 1, "times the boss music starts")
      equal(H.count_calls(calls, "music.loop", "combat"), 0, "times the combat music starts")
      equal(#game.enemies, 1)
      equal(game.enemies[1].kind, "B")
      equal(game.enemies[1].health, 62.5)
      H.kill_everything(game)
      equal(game.state, "boss_defeated")
      H.step_until(function() return game.wave == 21 and game.formation_ready end)
      equal(#game.enemies, 18)
   end,

   ["a run can only start from waves 1 to 10"] = function()
      local game = H.new_game(10)
      State.records.max_wave = 10
      H.kill_everything(game)
      H.step_until(function() return game.wave == 11 end)
      H.kill_everything(game)
      equal(game.state, "transition")
      State.input.pressed = {right = true}
      for _ = 1, 20 do Title.update(1 / 60) end
      equal(State.selected_wave, 10, "last wave to choose")
      State.input.pressed = {left = true}
      for _ = 1, 20 do Title.update(1 / 60) end
      equal(State.selected_wave, 1, "first wave to choose")
   end,

   ["beating the boss pays the wave clear bonus and shows it"] = function()
      local game = H.new_game(10)
      game.wave_time = 20.5
      H.kill_everything(game)
      equal(game.state, "boss_defeated")
      equal(game.score, 180 * 10 * 3)
      local shown = {}
      for _, message in ipairs(field_messages()) do shown[message.text] = true end
      assert(shown["Bonus: 5400"], "the bonus is not shown")
      assert(shown["Time: 00:20"], "the time is not shown")
   end,

   ["wave messages are in the vertical middle of the field"] = function()
      local LINE = 12 -- the height of the font
      local function check(what)
         local messages = field_messages()
         local top, bottom = messages[1].y, messages[#messages].y + LINE
         assert(math.abs((top + bottom) / 2 - 120) <= 1, what.." goes from "..top.." to "..bottom)
      end
      H.new_game()
      GamePlay.enter()
      check("the start of a run")
      for _, wave in ipairs({1, 10}) do
         local game = H.new_game(wave)
         H.kill_everything(game)
         check("the end of wave "..wave)
      end
   end,

   ["fast clears multiply the bonus"] = function()
      local bonus, mult = Score.wave_bonus(2, 5)
      equal(mult, 3)
      equal(bonus, 195 * 2 * 3)
      equal(Score.wave_bonus(1, 300), 0)
   end,

   ["high scores stay sorted and survive a reload"] = function()
      local records = {scores = {500, 400, 300, 200, 100}, max_wave = 4}
      equal(Leaderboard.add(records, 350), 3)
      equal(Leaderboard.add(records, 50), nil)
      equal(table.concat(records.scores, ","), "500,400,350,300,200")
      local loaded = Leaderboard.load()
      equal(loaded.scores[3], 350)
      equal(loaded.max_wave, 4)
   end,

   ["a save from the 128x128 version keeps its waves but not its scores"] = function()
      neko.save({scores = {9000, 8000, 700, 60, 5}, max_wave = 4})
      H.new_game()
      State.records = Leaderboard.load()
      equal(table.concat(State.records.scores, ","), "0,0,0,0,0")
      State.input.pressed = {right = true}
      for _ = 1, 20 do Title.update(1 / 60) end
      equal(State.selected_wave, 4, "last wave to choose")

      Leaderboard.add(State.records, 120)
      local loaded = Leaderboard.load()
      equal(table.concat(loaded.scores, ","), "120,0,0,0,0", "scores after the first new run")
      equal(loaded.max_wave, 4, "waves after the first new run")
   end,

   ["unlocking a wave in an old save doesn't bring its scores back"] = function()
      neko.save({scores = {9000, 8000, 700, 60, 5}, max_wave = 4})
      Leaderboard.unlock_wave(Leaderboard.load(), 5)
      local loaded = Leaderboard.load()
      equal(loaded.scores[1], 0)
      equal(loaded.max_wave, 5)
   end,

   ["a save that can't be used is replaced by an empty one"] = function()
      local bad = {
         "text", 5, {}, {1, 2}, {version = "2", scores = "many", max_wave = "4"},
         {version = 2, scores = {a = 1}, max_wave = {4}}, {version = 2, scores = 7, max_wave = true},
      }
      for i, saved in ipairs(bad) do
         local records = load_save(function() return saved end)
         equal(table.concat(records.scores, ","), "0,0,0,0,0", "scores of save "..i)
         equal(records.max_wave, 1, "waves of save "..i)
      end
      -- what the engine does with a file that isn't JSON
      local records = load_save(function() error("load: parse: key must be a string at line 1 column 2", 0) end)
      equal(table.concat(records.scores, ","), "0,0,0,0,0")
      equal(records.max_wave, 1)
   end,

   ["the furthest wave of a save is a whole number from 1 to 10"] = function()
      for saved, expected in pairs({[4] = 4, [10] = 10, [11] = 10, [1e300] = 10, [0] = 1, [-3] = 1, [4.5] = 4}) do
         local records = load_save(function() return {version = 2, scores = {}, max_wave = saved} end)
         equal(records.max_wave, expected, "waves saved as "..saved)
         equal(math.type(records.max_wave), "integer")
      end
   end,

   ["bad scores in a save are left out"] = function()
      local records = load_save(function()
         return {version = 2, scores = {100, "9000", -5, 300, 2.5, false, 200, 1e300, 50, 40, 30}, max_wave = 4}
      end)
      equal(table.concat(records.scores, ","), "300,200,100,50,40")
      equal(records.max_wave, 4)
   end,

   ["a combo still running at death counts for the best combo"] = function()
      for running, best in pairs({[9] = 9, [3] = 5}) do
         local game = H.new_game()
         game.player.health, game.score = 1, 40
         game.best_combo, game.combo = 5, running
         Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
         step(67)
         equal(State.next_scene, "game_over")
         GameOver.enter()
         equal(game.best_combo, best, "best combo after dying at x"..running)
         equal(game.score, 40, "score")
      end
   end,
}
