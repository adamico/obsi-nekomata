local H = require("tests.helper")
local equal = H.equal
local Page = assert(loadfile("tools/.sound_test/page.lua"))()

---@return table
local function new_song()
   return {
      instruments = {bass = {model = synth.VA}},
      phrases = {["01"] = {steps = "F2, -", instrument = "bass"}},
      chains = {quiet = {"01"}, drums = {"01"}, ending = {"01"}},
      rows = {
         {"quiet", loop_start = true, loop_back = true},
         {"drums", loop_start = true},
         {"drums", loop_back = true},
         {"ending", stop = true},
      },
   }
end

---@param catalog table
---@param run fun(page: table)
local function with_page(catalog, run)
   State = {time = 0}
   package.loaded["songs.night"] = new_song()
   package.loaded["songs.day"] = new_song()
   local ok, message = pcall(run, Page.new(catalog))
   package.loaded["songs.night"], package.loaded["songs.day"] = nil, nil
   synth.stop_all()
   music.stop()
   song.stop_all()
   if not ok then error(message, 0) end
end

---@param page table
---@param label string
local function press(page, label)
   for _, button in ipairs(page.buttons) do
      if button.label == label then return Page.press(page, button) end
   end
   error("no button "..label, 2)
end

---@param page table
---@return string
local function labels(page)
   local all = {}
   for _, button in ipairs(page.buttons) do all[#all + 1] = button.label end
   return table.concat(all, ", ")
end

---@param calls SoundCall[]
---@return string
local function written(calls)
   local lines = {}
   for _, made in ipairs(calls) do
      lines[#lines + 1] = made.call.." "..(made.name or "?")..(made.row and " "..made.row or "")
   end
   return table.concat(lines, ", ")
end

return {
   ["there is a button for each sound and piece of music, an intro sharing the one of its loop"] = function()
      with_page({sounds = {"hit", "shot"}, music = {"game_over", "game_over_intro", "title"}, songs = {}}, function(page)
         equal(labels(page), "game_over, title, hit, shot")
      end)
   end,

   ["a sound's button plays it as the game does"] = function()
      with_page({sounds = {"hit", "shot"}, music = {}, songs = {}}, function(page)
         equal(written(H.record_sounds(function() press(page, "shot") end)), "synth.sfx shot")
      end)
   end,

   ["a sound with a scale has one button, which climbs it until everything is stopped"] = function()
      with_page({sounds = {"combo_hit"}, music = {}, songs = {}}, function(page)
         local function pitch()
            local calls = H.record_sounds(function() press(page, "combo_hit") end)
            Page.update(page, 0.1)
            return calls[1].freq
         end
         equal(labels(page), "combo_hit")
         local bottom = pitch()
         H.near(pitch() / bottom, 2 ^ (2 / 12), "second press")
         press(page, "combo_hit")
         press(page, "combo_hit")
         Page.update(page, 0.1)
         H.near(pitch() / bottom, 2 ^ (5 / 12), "after a third press and one too soon to be heard")
         Page.stop(page)
         equal(pitch(), bottom, "after a stop")
      end)
   end,

   ["a sound's button stays lit when it is clicked again too soon to restart it"] = function()
      with_page({sounds = {"burnout"}, music = {}, songs = {}}, function(page)
         press(page, "burnout")
         press(page, "burnout")
         H.with_patched(synth, {is_playing = function(voice) return math.type(voice) == "integer" end}, function()
            equal(Page.is_playing(page, page.buttons[1]), true)
         end)
      end)
   end,

   ["music with an intro goes on to its loop"] = function()
      with_page({sounds = {}, music = {"game_over", "game_over_intro"}, songs = {}}, function(page)
         local calls = H.record_sounds(function()
            press(page, "game_over")
            for _ = 1, 7 do Page.update(page, 1) end
         end)
         equal(H.count_calls(calls, "music.play", "game_over_intro"), 1, "intros")
         equal(H.count_calls(calls, "music.loop", "game_over"), 1, "loops")
      end)
   end,

   ["a song has a button for each section, named by its first chain"] = function()
      with_page({sounds = {}, music = {}, songs = {"night"}}, function(page)
         equal(labels(page), "night 1 quiet, night 2 drums, night 3 ending")
      end)
   end,

   ["a section's button starts the song there"] = function()
      with_page({sounds = {}, music = {}, songs = {"night"}}, function(page)
         local calls = H.record_sounds(function() press(page, "night 2 drums") end)
         equal(H.count_calls(calls, "song.play", "night"), 1, "starts")
         equal(calls[#calls].row, 1, "row")
      end)
   end,

   ["another section of the song that plays follows on the beat"] = function()
      with_page({sounds = {}, music = {}, songs = {"night"}}, function(page)
         press(page, "night 1 quiet")
         equal(written(H.record_sounds(function() press(page, "night 3 ending") end)), "song.jump ? 3")
      end)
   end,

   ["one piece of music plays at a time"] = function()
      with_page({sounds = {}, music = {"title"}, songs = {"day", "night"}}, function(page)
         local calls = H.record_sounds(function()
            press(page, "night 1 quiet")
            press(page, "day 1 quiet")
            press(page, "title")
         end)
         equal(H.count_calls(calls, "song.stop", "night"), 1, "stops of the first song")
         equal(H.count_calls(calls, "song.stop", "day"), 1, "stops of the second song")
         equal(calls[#calls].name, "title", "last start")
         calls = H.record_sounds(function() press(page, "day 1 quiet") end)
         equal(H.count_calls(calls, "music.stop"), 1, "stops of the recording")
      end)
   end,

   ["stop silences everything"] = function()
      with_page({sounds = {"burnout"}, music = {}, songs = {"night"}}, function(page)
         press(page, "burnout")
         press(page, "night 1 quiet")
         local calls = H.record_sounds(function() Page.stop(page) end)
         equal(H.count_calls(calls, "synth.stop_all"), 1, "stops of the sounds")
         equal(H.count_calls(calls, "song.stop"), 1, "stops of the song")
         for _, button in ipairs(page.buttons) do equal(Page.is_playing(page, button), false, button.label) end
      end)
   end,
}
