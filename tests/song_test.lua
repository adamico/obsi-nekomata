local Audio = require("src.audio")
local Bullet = require("src.bullet")
local GameOver = require("src.scenes.game_over")
local Title = require("src.scenes.title")
local H = require("tests.helper")
local equal, step = H.equal, H.step

---@param call SoundCall
---@return string text what happened to which music, with the section of a Song
local function describe(call)
   local text = call.call.." "..(call.name or "?")
   if not call.row then return text end
   if not call.name then return text.." "..call.row end
   return text.." "..require("songs."..call.name).rows[call.row + 1][1]
end

---@param calls SoundCall[]
---@return string
local function music_of(calls)
   local lines = {}
   for _, call in ipairs(calls) do
      if call.call:match("^music") or call.call:match("^song") then lines[#lines + 1] = describe(call) end
   end
   return table.concat(lines, ", ")
end

---@param run fun()
---@return string
local function record_music(run)
   return music_of(H.record_sounds(run))
end

---@param section string
---@return integer row the first row of this section, counting from 0
local function row_of(section)
   for index, row in ipairs(require("songs.combat_1").rows) do
      if row[1] == section then return index - 1 end
   end
   error("no section "..section, 2)
end

---@param name string
---@param run fun()
local function wait_for(name, run)
   for _ = 1, 600 do
      if State.game.player.state == name then return end
      run()
   end
   error("the ship is never "..name, 2)
end

local function play_until_fight()
   wait_for("moving", function() step(1) end)
end

local function clear_wave()
   for _, e in ipairs(State.game.enemies) do e.dead = true end
   State.game.spawn_queue = {}
   step(1)
end

return {
   ["the Song starts quiet as the first Formation flies in, and gets the Wave's layers for the fight"] = function()
      local layers = {
         [1] = "waves_1", [3] = "waves_1", [4] = "waves_4", [6] = "waves_4", [7] = "waves_7", [9] = "waves_7",
         [11] = "waves_1", [15] = "waves_4", [29] = "waves_7",
      }
      for wave in pairs(layers) do
         H.start_wave(wave)
         local fly_in = record_music(function() step(1) end)
         assert(fly_in:match("song.play combat_1 quiet$"), "wave "..wave.." flies in: "..fly_in)
      end
      for wave, section in pairs(layers) do
         local music = record_music(function()
            H.start_wave(wave)
            play_until_fight()
         end)
         assert(music:match("song.play combat_1 quiet, song.jump combat_1 "..section.."$"), "wave "..wave..": "..music)
      end
   end,

   ["the get ready music ends over the Song, but the Boss's and the victory music don't"] = function()
      H.start_wave(1)
      equal(record_music(function() step(1) end):match("music.stop"), nil, "stops of the get ready music")
      for _, name in ipairs({"boss", "victory"}) do
         Audio.music(name)
         equal(record_music(function() Audio.play_song("combat_1", "quiet") end):match("music.stop"), "music.stop", name)
      end
   end,

   ["clearing a Wave sends the Song back to its quiet section, and it plays on into the next Wave"] = function()
      local calls = H.record_sounds(function()
         H.start_wave(3)
         play_until_fight()
         H.set_song_clock(row_of("waves_1"))
         clear_wave()
         H.set_song_clock(row_of("quiet"))
         Audio.update(1 / 60)
         wait_for("pre_entry", function() step(1) end)
         play_until_fight()
      end)
      equal(H.count_calls(calls, "song.play", "combat_1"), 1, "times the Song starts")
      equal(H.count_calls(calls, "song.stop", "combat_1"), 0, "times the Song stops")
      equal(
         music_of(calls):match("song.jump.*$"),
         "song.jump combat_1 waves_1, song.jump combat_1 quiet, music.play wave_clear, song.jump combat_1 waves_4"
      )
   end,

   ["the wave clear music waits for the quiet section"] = function()
      H.start_wave(1)
      play_until_fight()
      equal(record_music(function()
         H.set_song_clock(row_of("waves_1") + 3)
         clear_wave()
         Audio.update(1 / 60)
      end), "song.jump ? 0", "in the loud section")
      equal(record_music(function()
         H.set_song_clock(row_of("quiet"))
         Audio.update(1 / 60)
         Audio.update(1 / 60)
      end), "music.play wave_clear", "in the quiet section")
   end,

   ["the Song stops after Wave 9, and the wave clear music starts at once"] = function()
      local music = record_music(function()
         H.start_wave(9)
         play_until_fight()
         clear_wave()
      end)
      assert(music:match("song.stop combat_1, music.stop [^,]*, music.play wave_clear$"), music)
   end,

   ["the Song stops on game over and on the title screen"] = function()
      for name, scene in pairs({game_over = GameOver, title = Title}) do
         local music = record_music(function()
            H.start_wave(1)
            play_until_fight()
            if name == "game_over" then
               State.game.player.health = 1
               Bullet.spawn(State.game.player.x, State.game.player.y, "normal", "enemy")
               step(1)
               equal(State.next_scene, "game_over")
            end
            scene.enter()
            for _ = 1, 10 do Audio.update(1 / 60) end
         end)
         assert(music:match("song.stop combat_1, music.%a+ "..name.."[_%a]*$"), music)
      end
   end,

   ["after a live reload the Song starts again in the section that was playing"] = function()
      for section, play in pairs({quiet = function() step(1) end, waves_4 = play_until_fight}) do
         H.start_wave(5)
         play()
         H.reload_audio()
         equal(record_music(function()
            Audio.update(1 / 60)
            Audio.update(1 / 60)
         end), "song.play combat_1 "..section)
      end
   end,

   ["every song file compiles"] = function()
      local count = 0
      for path in assert(io.popen("ls songs")):lines() do
         song.compile(require("songs."..assert(path:match("^(.+)%.lua$"), path)))
         count += 1
      end
      assert(count > 0, "no song files")
   end,

   ["the rows of a combat Song are one bar long"] = function()
      local data = require("songs.combat_1")
      for name, phrase in pairs(data.phrases) do equal(#phrase.steps, 4 * phrase.steps_per_beat, name) end
      for name, chain in pairs(data.chains) do equal(#chain, 1, name) end
   end,
}
