local Audio = require("src.audio")
local Title = require("src.scenes.title")
local H = require("tests.helper")
local equal, step = H.equal, H.step

---@param calls SoundCall[]
---@param name string
---@return SoundCall|nil
local function start_of(calls, name)
   return H.matching(calls, {call = "song.play", name = name})[1]
end

local function start_without_music()
   H.new_game(1)
   Audio.stop_music()
end

return {
   ["a run starts with the get ready Jingle, which is over when the combat Song starts"] = function()
      local calls = H.record_sounds(function()
         H.new_game(1)
         State.game.state = "run_start"
         equal(H.is_jingle_over(), false, "over as the run starts")
         H.step_until(function()
            local was_over = H.is_jingle_over()
            if State.song then equal(was_over, true, "over as the Song starts") end
            return State.song
         end)
      end)
      equal(H.count_calls(calls, "song.play", "get_ready"), 1, "starts of get ready")
      equal(H.count_calls(calls, "song.play", "combat_1"), 1, "starts of the Song")
   end,

   ["a Jingle plays once, and is over after its length"] = function()
      start_without_music()
      local calls = H.record_sounds(function()
         Audio.play_jingle("wave_clear")
         H.wait_for_music(1.7)
         equal(H.is_jingle_over(), false, "over after 1.7 s")
         H.wait_for_music(0.1)
         equal(H.is_jingle_over(), true, "over after 1.8 s")
         H.wait_for_music(3)
      end)
      equal(H.count_calls(calls, "song.play", "wave_clear"), 1, "starts")
   end,

   ["a Jingle in place of the music stops the Song"] = function()
      start_without_music()
      Audio.play_song("combat_1", "waves_1")
      Audio.play_jingle("get_ready")
      equal(State.song, nil, "Song")
      local calls = H.record_sounds(function() H.wait_for_music(3) end)
      equal(#H.matching(calls, {call = "song.play"}), 0, "starts after it")
   end,

   ["a Jingle that waits for the beat is not over"] = function()
      start_without_music()
      H.record_sounds(function()
         Audio.play_song("combat_1", "waves_1")
         H.set_song_clock(8, 0)
         Audio.play_on_beat("wave_clear", "quiet")
         H.wait_for_music(0.2)
         equal(H.is_jingle_over(), false, "before the beat")
         H.set_song_clock(8, 4)
         H.wait_for_music(0.2)
         equal(H.is_jingle_over(), false, "on the beat")
         H.wait_for_music(1.8)
         equal(H.is_jingle_over(), true, "at its end")
      end)
   end,

   ["over a Song a Jingle takes the Song's tempo, and is over sooner in a faster one"] = function()
      start_without_music()
      local fast = setmetatable({bpm = 140}, {__index = require("songs.combat_1")})
      package.loaded["songs.fast"] = fast
      local ok, message = pcall(function()
         local calls = H.record_sounds(function()
            Audio.play_song("fast", "waves_1")
            Audio.play_on_beat("wave_clear", "quiet")
            H.set_song_clock(8, 4)
            H.wait_for_music(1.55)
         end)
         equal(start_of(calls, "wave_clear").bpm, 140, "tempo")
         equal(H.is_jingle_over(), true, "over after 3.5 beats")
      end)
      package.loaded["songs.fast"] = nil
      Audio.stop_music()
      if not ok then error(message, 0) end
   end,

   ["alone, a Jingle has its own tempo"] = function()
      start_without_music()
      equal(start_of(H.record_sounds(function() Audio.play_jingle("wave_clear") end), "wave_clear").bpm, 120)
   end,

   ["leaving the screen stops the Jingle"] = function()
      local calls = H.record_sounds(function()
         start_without_music()
         Audio.play_jingle("wave_clear")
         Title.enter()
         H.wait_for_music(3)
      end)
      equal(H.count_calls(calls, "song.stop", "wave_clear"), 1, "stops")
      equal(H.is_jingle_over(), true)
   end,

   ["after a live reload the Jingle starts again, together with the Song it plays over"] = function()
      start_without_music()
      Audio.play_song("combat_1", "waves_1")
      Audio.play_on_beat("wave_clear", "quiet")
      H.reload_audio()
      H.wait_for_music(1.5)
      H.reload_audio()
      local calls = H.record_sounds(function() H.wait_for_music(1.5) end)
      equal(H.count_calls(calls, "song.play", "combat_1"), 1, "starts of the Song")
      equal(H.count_calls(calls, "song.play", "wave_clear"), 1, "starts of the Jingle")
      equal(H.is_jingle_over(), false, "over before its new end")
      H.wait_for_music(0.3)
      equal(H.is_jingle_over(), true, "over at its new end")
   end,

   ["a live reload after a Jingle's end doesn't bring it back"] = function()
      start_without_music()
      Audio.play_jingle("wave_clear")
      H.wait_for_music(2)
      H.reload_audio()
      equal(#H.matching(H.record_sounds(function() H.wait_for_music(1) end), {call = "song.play"}), 0, "starts")
   end,

   ["the next Wave doesn't cut off the wave clear Jingle, which ends before the fight"] = function()
      local game = H.start_wave(3)
      H.step_until(function() return game.player.state == "moving" end)
      H.record_sounds(function()
         H.set_song_clock(8, 0)
         H.kill_everything(game)
         step(29)
         H.set_song_clock(8, 4)
         H.step_until(function() return game.state == "combat" end)
         equal(H.is_jingle_over(), false, "over as the Formation flies in")
         H.step_until(function() return State.song.section ~= "quiet" end)
         equal(H.is_jingle_over(), true, "over as the fight starts")
      end)
   end,

   ["the wave clear Jingle that plays alone after Wave 9 is over when the Boss flies in"] = function()
      local game = H.start_wave(9)
      H.step_until(function() return game.player.state == "moving" end)
      H.kill_everything(game)
      equal(H.is_jingle_over(), false, "over at once")
      H.step_until(H.is_jingle_over)
      equal(game.wave, 9)
   end,
}
