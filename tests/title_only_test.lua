local Audio = require("src.audio")
local Bullet = require("src.bullet")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local Title = require("src.scenes.title")
local equal = H.equal

---@param calls SoundCall[]
---@return string sounds what starts, moves or stops, in order
local function describe(calls)
   local lines = {}
   for _, call in ipairs(calls) do lines[#lines + 1] = call.call.." "..(call.name or "?") end
   return table.concat(lines, ", ")
end

---A Demo of this wave while the title Song plays alone.
---@param wave integer
---@return Game
local function start_demo(wave)
   local game = H.start_game("demo", wave)
   Title.enter()
   Audio.cut_to_title()
   return game
end

---Taps, charges and burns out, kills everything, then flies on.
---@param game Game
local function fight(game)
   game.player.health = 99
   H.fly_until(function() return game.player.state == "moving" end)
   for _ = 1, 12 do
      H.fly(2, true)
      H.fly(2)
   end
   H.fly(240)
   H.fly(90, true)
   H.fly(60)
   for _, e in ipairs(game.enemies) do
      e.health, e.timers.invincible = 1, 0
      Bullet.spawn(e.x, e.y, "charged", "player")
   end
   H.fly(1)
   for _, e in ipairs(game.enemies) do e.dead = true end
   game.spawn_queue = {}
   H.fly(300)
end

---@param game Game
local function lose_ship(game)
   H.fly_until(function() return game.player.state == "moving" end, 1200)
   game.player.health, game.player.timers.invincible, game.shield = 1, 0, nil
   Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
   H.fly_until(function() return game.over end)
end

---@return string sounds of the start of a Run in Wave 1, with a Charged Shot
local function sounds_of_run()
   math.randomseed(1)
   State.selected_wave = 1
   return describe(H.record_sounds(function()
      GamePlay.enter()
      H.step_until(function() return State.game.player.state == "moving" end)
      H.step(90, true)
      H.step(30)
      H.lose_ship(State.game)
      H.step(60)
   end))
end

return {
   ["with the sound cut down, only the title Song plays through fights, a cleared Wave and both destructions"] = function()
      for _, wave in ipairs({5, 9, 10}) do
         local game = start_demo(wave)
         equal(describe(H.record_sounds(function()
            fight(game)
            lose_ship(game)
            Title.enter()
         end)), "", "sounds of wave "..wave)
         equal(State.song and State.song.name, "title", "Song after wave "..wave)
      end
   end,

   ["cutting the sound down stops all that plays but the title Song"] = function()
      local game = H.start_game("demo", 5)
      H.fly_until(function() return game.player.state == "moving" end)
      H.fly(30, true)
      equal(describe(H.record_sounds(Audio.cut_to_title)), "synth.stop ?, song.stop ?", "charge and combat Song")
      Audio.restore()
      Audio.play_jingle("victory")
      equal(describe(H.record_sounds(Audio.cut_to_title)), "song.stop ?", "Jingle")
      equal(describe(H.record_sounds(function() Audio.play_song("title", "intro") end)), "song.play title")
   end,

   ["a Jingle that is left out still gives its length"] = function()
      H.new_game()
      for _, name in ipairs({"victory", "get_ready", "boss_warning"}) do
         Audio.restore()
         local length = Audio.play_jingle(name)
         start_demo(5)
         equal(Audio.play_jingle(name), length, name)
      end
   end,

   ["after a live reload once a Wave is cleared, the title Song still plays alone"] = function()
      local game = start_demo(5)
      fight(game)
      H.reload_audio()
      equal(describe(H.record_sounds(function() fight(game) end)), "song.play title")
   end,

   ["with the sound back, a Run has all its sounds"] = function()
      H.new_game()
      Title.enter()
      local expected = sounds_of_run()
      assert(expected:find("synth.sfx charge_ready", 1, true), expected)
      start_demo(5)
      H.fly(200)
      Audio.restore()
      equal(sounds_of_run(), expected)
   end,
}
