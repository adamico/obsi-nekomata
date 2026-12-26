local Audio = require("src.audio")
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
   ["each Cycle's Song starts quiet as a Formation flies in, and gets the Wave's layers for the fight"] = function()
      local fights = {
         [1] = "combat_1 waves_1", [3] = "combat_1 waves_1", [4] = "combat_1 waves_4", [6] = "combat_1 waves_4",
         [7] = "combat_1 waves_7", [9] = "combat_1 waves_7",
         [11] = "combat_2 waves_1", [13] = "combat_2 waves_1", [14] = "combat_2 waves_4", [16] = "combat_2 waves_4",
         [17] = "combat_2 waves_7", [19] = "combat_2 waves_7",
         [21] = "combat_3 waves_1", [23] = "combat_3 waves_1", [24] = "combat_3 waves_4", [26] = "combat_3 waves_4",
         [27] = "combat_3 waves_7", [29] = "combat_3 waves_7",
         [31] = "combat_1 waves_1", [44] = "combat_2 waves_4",
      }
      for wave, fight in pairs(fights) do
         local quiet = "song.play "..fight:match("%S+").." quiet"
         H.start_wave(wave)
         local fly_in = record_music(function() step(1) end)
         assert(fly_in:match(quiet.."$"), "wave "..wave.." flies in: "..fly_in)
         local music = record_music(function()
            H.start_wave(wave)
            play_until_fight()
         end)
         assert(music:match(quiet..", song.jump "..fight.."$"), "wave "..wave..": "..music)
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

   ["on the beat after a Wave is cleared the wave clear music starts and the Song goes back to its quiet section"] = function()
      for cleared, beat in pairs({[0] = 4, [3] = 4, [6] = 8, [15] = 0}) do
         local loud = row_of("waves_1") + 2
         H.start_wave(3)
         play_until_fight()
         equal(record_music(function()
            H.set_song_clock(loud, cleared)
            clear_wave()
            step(1)
            H.set_song_clock(loud, cleared // 4 * 4 + 3)
            step(1)
         end), "", "before the beat, cleared on step "..cleared)
         equal(record_music(function()
            H.set_song_clock(beat == 0 and loud + 1 or loud, beat)
            step(3)
         end), "song.stop ?, song.play combat_1 quiet, music.play wave_clear", "on step "..beat)
      end
   end,

   ["the Song plays on from a cleared Wave into the next one"] = function()
      local music = record_music(function()
         H.start_wave(3)
         play_until_fight()
         clear_wave()
         H.set_song_clock(row_of("waves_1"), 4)
         step(1)
         wait_for("pre_entry", function() step(1) end)
         play_until_fight()
      end)
      assert(music:match("song.play combat_1 quiet, music.play wave_clear, song.jump combat_1 waves_4$"), music)
   end,

   ["the wave clear music is neither lost nor repeated by a live reload before the beat"] = function()
      H.start_wave(3)
      play_until_fight()
      clear_wave()
      H.reload_audio()
      equal(record_music(function() step(30) end), "song.play combat_1 quiet, music.play wave_clear")
   end,

   ["a fight that starts before the beat doesn't lose the wave clear music"] = function()
      H.start_wave(3)
      play_until_fight()
      local music = record_music(function()
         H.set_song_clock(row_of("waves_1"), 1)
         clear_wave()
         Audio.play_song("combat_1", "waves_4")
         H.set_song_clock(row_of("waves_1"), 4)
         step(3)
      end)
      equal(music, "song.stop ?, song.play combat_1 quiet, music.play wave_clear, song.jump combat_1 waves_4")
   end,

   ["the wave clear music starts at once when no Song plays"] = function()
      H.new_game(3)
      equal(record_music(function() clear_wave() end), "music.play wave_clear")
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
               H.lose_ship(State.game)
               H.step_until(function() return State.next_scene == "game_over" end)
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

   ["the rows of a combat Song are one bar long, with four steps a beat on the kick's track"] = function()
      for _, song_name in ipairs({"combat_1", "combat_2", "combat_3"}) do
         local data = require("songs."..song_name)
         for index, row in ipairs(data.rows) do
            local phrase = data.phrases[data.chains[row[2]][1]]
            equal(phrase.steps_per_beat, 4, song_name.." steps per beat of row "..index)
         end
         for name, phrase in pairs(data.phrases) do
            equal(#phrase.steps, 4 * phrase.steps_per_beat, song_name.." "..name)
         end
         for name, chain in pairs(data.chains) do equal(#chain, 1, song_name.." "..name) end
      end
   end,
}
