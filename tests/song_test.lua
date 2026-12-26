local Audio = require("src.audio")
local GameOver = require("src.scenes.game_over")
local GamePlay = require("src.scenes.game_play")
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
      if call.call:match("^song") then lines[#lines + 1] = describe(call) end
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

local function play_until_fight()
   H.step_until(function() return State.game.player.state == "moving" end)
end

---@param score integer of the run that the game over screen follows
local function end_run(score)
   H.new_game()
   State.records.scores = {500, 400, 300, 200, 100}
   State.game.score = score
   H.lose_ship(State.game)
   H.step_until(function() return State.next_scene == "game_over" end)
   GameOver.enter()
end

local function clear_wave()
   H.kill_everything(State.game)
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

   ["on the beat after a Wave is cleared the wave clear Jingle starts and the Song turns quiet"] = function()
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
         end), "song.stop ?, song.play combat_1 quiet, song.play wave_clear", "on step "..beat)
      end
   end,

   ["the Song plays on from a cleared Wave into the next one"] = function()
      local music = record_music(function()
         H.start_wave(3)
         play_until_fight()
         clear_wave()
         H.set_song_clock(row_of("waves_1"), 4)
         step(1)
         H.step_until(function() return State.game.player.state == "pre_entry" end)
         play_until_fight()
      end)
      assert(music:match("song.play combat_1 quiet, song.play wave_clear, .*song.jump combat_1 waves_4$"), music)
   end,

   ["each fight goes on with the phrase of its section after the one where the last fight ended"] = function()
      local cases = {
         {wave = 1, section = "waves_1", bars = {0, 2, 8, 15, 0}},
         {wave = 4, section = "waves_4", bars = {0, 7, 8}},
         {wave = 7, section = "waves_7", bars = {0, 12, 16, 23, 0}},
      }
      for _, case in ipairs(cases) do
         local first = row_of(case.section)
         for i = 1, #case.bars, 2 do
            if i == 1 then H.start_wave(case.wave) end
            local calls = H.record_sounds(play_until_fight)
            local jumps = H.matching(calls, {call = "song.jump"})
            equal(jumps[#jumps].row - first, case.bars[i], case.section.." bar of fight "..(i + 1) // 2)
            local left_in = case.bars[i + 1]
            if left_in then
               H.record_sounds(function()
                  H.set_song_clock(first + left_in, 0)
                  clear_wave()
                  H.set_song_clock(first + left_in, 4)
                  H.step_until(function() return State.game.player.state == "pre_entry" end)
               end)
            end
         end
      end
   end,

   ["a new run starts the Wave's section from its first bar"] = function()
      H.start_wave(1)
      play_until_fight()
      H.record_sounds(function()
         H.set_song_clock(row_of("waves_1") + 2, 0)
         clear_wave()
         H.set_song_clock(row_of("waves_1") + 2, 4)
         step(10)
      end)
      local music = record_music(function()
         H.start_wave(1)
         play_until_fight()
      end)
      assert(music:match("song.jump combat_1 waves_1$"), music)
   end,

   ["the wave clear Jingle is neither lost nor repeated by a live reload before the beat"] = function()
      H.start_wave(3)
      play_until_fight()
      clear_wave()
      H.reload_audio()
      equal(record_music(function() step(30) end), "song.play combat_1 quiet, song.play wave_clear")
   end,

   ["a fight that starts before the beat doesn't lose the wave clear Jingle"] = function()
      H.start_wave(3)
      play_until_fight()
      local music = record_music(function()
         H.set_song_clock(row_of("waves_1"), 1)
         clear_wave()
         Audio.play_song("combat_1", "waves_4")
         H.set_song_clock(row_of("waves_1"), 4)
         step(3)
      end)
      equal(music, "song.stop ?, song.play combat_1 quiet, song.play wave_clear, song.jump combat_1 waves_4")
   end,

   ["the wave clear Jingle starts at once when no Song plays"] = function()
      H.new_game(3)
      local music = record_music(clear_wave)
      assert(music:match("song.play wave_clear$"), music)
   end,

   ["the Song stops after Wave 9, and the wave clear Jingle starts at once"] = function()
      local music = record_music(function()
         H.start_wave(9)
         play_until_fight()
         clear_wave()
      end)
      assert(music:match("song.stop combat_1, .*song.play wave_clear$"), music)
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
         assert(music:match("song.stop combat_1, .*song.play "..name.." intro$"), music)
      end
   end,

   ["the title Song stops as a run starts"] = function()
      H.new_game()
      Title.enter()
      local music = record_music(function()
         H.wait_for_music(1)
         GamePlay.enter()
         H.wait_for_music(1)
      end)
      assert(music:match("^song.stop.*, song.play get_ready$"), music)
      equal(State.song, nil, "Song")
   end,

   ["the title and game over Songs play an intro once, then loop all that follows it"] = function()
      for _, name in ipairs({"title", "game_over"}) do
         local sections = Audio.sections(name)
         equal(#sections, 2, name.."'s sections")
         equal(sections[1].name, "intro", name.."'s first section")
         equal(sections[2].name, "loop", name.."'s second section")
         local rows = require("songs."..name).rows
         for index, row in ipairs(rows) do
            equal(row.loop_start, index == sections[2].row + 1 or nil, name.."'s loop start in row "..index)
            equal(row.loop_back, index == #rows or nil, name.."'s loop end in row "..index)
            equal(row.stop, nil, name.."'s stop in row "..index)
         end
      end
   end,

   ["a score that isn't the best starts the game over Song with its intro, without the new record Jingle"] = function()
      for _, score in ipairs({50, 500, 450}) do
         local music = record_music(function()
            end_run(score)
            H.wait_for_music(10)
         end)
         assert(music:match("song.play game_over intro$"), music)
         equal(music:match("new_record"), nil, "Jingle at "..score)
      end
   end,

   ["with a new best score the new record Jingle plays in place of the game over Song's intro"] = function()
      local music = record_music(function()
         end_run(501)
         H.step_until(function()
            Audio.update(1 / 60)
            return H.is_jingle_over()
         end)
         H.wait_for_music(1)
      end)
      assert(music:match("song.play new_record, song.stop new_record, .*song.play game_over loop$"), music)
      equal(music:match("game_over intro"), nil, "intro")
   end,

   ["the game over Song still follows the new record Jingle after a live reload"] = function()
      end_run(501)
      H.reload_audio()
      local music = record_music(function() H.wait_for_music(10) end)
      assert(music:match("^song.play new_record, .*song.play game_over loop$"), music)
   end,

   ["leaving the game over screen during the new record Jingle keeps its Song from starting"] = function()
      end_run(501)
      local music = record_music(function()
         H.wait_for_music(1)
         Title.enter()
         H.wait_for_music(10)
      end)
      equal(music:match("game_over"), nil, "game over Song")
      assert(music:match("song.play title intro$"), music)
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
