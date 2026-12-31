local Attract = require("src.attract")
local Audio = require("src.audio")
local Config = require("src.config")
local Game = require("tests.whole_game")
local H = require("tests.helper")
local Network = require("tests.scripted_network")
local equal, play, press = H.equal, Game.play, Game.press

local SHOOTERS = {{x = 84, y = 40}, {x = 236, y = 40}, {x = 84, y = 40}, {x = 236, y = 40}}
local WORDS = {"All", "your", "base", "are", "belong", "to", "us."}
---@type number[] seconds of the voice at which each word is said
local SAID_AT = {0, 0.28, 0.525, 1.525, 1.7, 2.3, 2.55}

local function open_message()
   press({down = true})
   for _, place in ipairs(SHOOTERS) do press({button = true, tap = {x = place.x, y = place.y}}) end
   equal(State.scene, "boss_message", "scene after the code")
end

---@param run fun(connections: ScriptedConnection[])
---@param saved table<string, any>?
local function with_message(run, saved)
   Network.with(function(connections)
      Game.start(saved)
      play(1)
      open_message()
      run(connections)
   end)
end

---@return string words on the screen, separated by spaces
local function shown_words()
   return (Game.texts():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

---@param calls SoundCall[]
---@return string sounds what starts or stops, in order
local function describe(calls)
   local lines = {}
   for _, call in ipairs(calls) do lines[#lines + 1] = call.call.." "..(call.name or "?") end
   return table.concat(lines, ", ")
end

---@param what string
local function assert_title(what)
   equal(State.scene, "title", "scene "..what)
   assert(Game.shows(Game.TITLE_TEXT), "Play isn't selected "..what)
end

return {
   ["the title Song stops for static, then the Boss speaks, and the Song starts again from its intro"] = function()
      Network.with(function()
         Game.start()
         play(1)
         equal(describe(H.record_sounds(open_message)), "synth.sfx menu_move, song.stop ?, synth.sfx static")
         equal(describe(H.record_sounds(function() play(0.45) end)), "", "sounds in the static")
         equal(describe(H.record_sounds(function() play(0.1) end)), "synth.sfx boss_voice", "sounds after the static")
         equal(describe(H.record_sounds(function() play(4.9) end)), "", "sounds until the end")
         local calls = H.record_sounds(function() play(0.1) end)
         equal(describe(calls), "song.play title", "sounds at the end")
         equal(calls[1].row, 0, "row of the Song")
      end)
   end,

   ["each word appears when it is said, and the whole phrase stays for 2 seconds"] = function()
      with_message(function()
         play(0.4)
         equal(shown_words(), "", "words in the static")
         play(0.1)
         local time = 0
         for i, word in ipairs(WORDS) do
            local before = SAID_AT[i] - 0.05
            if i > 1 then
               play(before - time)
               equal(shown_words(), table.concat(WORDS, " ", 1, i - 1), "words before "..word)
               time = before
            end
            play(SAID_AT[i] + 0.12 - time)
            assert(shown_words():find(word:sub(1, 1), 1, true), word.." hasn't started")
            time = SAID_AT[i] + 0.12
         end
         play(2.8 - time)
         equal(shown_words(), "All your base are belong to us.", "words at the end of the voice")
         play(2.1)
         equal(shown_words(), "All your base are belong to us.", "words at the end")
         play(0.2)
         assert_title("5.6 seconds after the code")
      end)
   end,

   ["any press brings the title back at once, silences the Boss and does nothing else"] = function()
      for name, pressed in pairs({
         button = {button = true}, tap = {button = true, tap = {x = 160, y = 100}},
         up = {up = true}, down = {down = true}, left = {left = true}, right = {right = true},
      }) do
         for _, moment in ipairs({
            {after = 0.2, sounds = "synth.stop static, song.play title"},
            {after = 2, sounds = "synth.stop boss_voice, song.play title"},
            {after = 4.5, sounds = "song.play title"},
         }) do
            local what = "after "..name.." at "..moment.after
            Network.with(function()
               Game.start({version = Config.RULES_VERSION, max_wave = 5})
               press({right = true})
               press({right = true})
               play(1)
               local calls = H.record_sounds(function()
                  open_message()
                  play(moment.after)
                  press(pressed)
                  assert_title(what)
                  play(1)
               end)
               local sounds = describe(calls)
               assert(sounds:sub(-#moment.sounds) == moment.sounds, "sounds "..what..": "..sounds)
               equal(H.count_calls(calls, "synth.stop", "static") + H.count_calls(calls, "synth.stop", "boss_voice"),
                  moment.after < 4 and 1 or 0, "stops "..what)
               assert_title("a second "..what)
               equal(State.selected_wave, 3, "Wave "..what)
            end)
         end
      end
   end,

   ["the Boss is large, in the middle and whole within the field"] = function()
      with_message(function()
         play(1)
         local boss = assert(H.matching(H.record_draws(Game.draw), {sprite = "B"})[1], "no Boss")
         equal(boss.w, 128, "width")
         equal(boss.h, 128, "height")
         equal(boss.x + boss.w / 2, 160, "middle")
         assert(boss.y >= 0 and boss.y + boss.h <= 240, "the Boss leaves the field")
      end)
   end,

   ["nothing bright covers the whole picture"] = function()
      with_message(function()
         for _ = 1, 55 do
            for _, call in ipairs(H.record_draws(Game.draw)) do
               local large = (call.w or 0) * (call.h or 0) > 320 * 240 / 4
               local dark = call.color == gfx.COLOR_BLACK or call.color == gfx.COLOR_DARK_BLUE
                  or call.sprite or call.alpha <= 0.1
               assert(not large or dark, "something bright and large")
            end
            play(0.1)
         end
      end)
   end,

   ["it can be opened again, and leaves what lasts as it was"] = function()
      with_message(function()
         local function what_lasts()
            State.online.wanted = {}
            return H.what_lasts()
         end
         local before = what_lasts()
         for _ = 1, 3 do
            play(6)
            assert_title("after the message")
            open_message()
         end
         press({up = true})
         equal(what_lasts(), before, "what lasts")
      end, {version = Config.RULES_VERSION, max_wave = 4, scores = {500, 400}})
   end,

   ["after it, 20 seconds without a press start the Attract Mode"] = function()
      H.with_patched(Attract, {ACTS = {}}, function()
         with_message(function()
            play(5.6)
            play(19.7)
            assert_title("before 20 seconds")
            play(0.5)
            equal(State.scene, "attract", "scene after 20 seconds")
         end)
      end)
   end,

   ["an Unsent Score still goes out during it"] = function()
      Network.with(function(connections)
         Game.start({
            unsent_run = {rules = Config.RULES_VERSION, score = 900, start_wave = 1, wave = 3, seconds = 50},
            identity = {posting = true, letters = "NEK", id = "0123456789abcdef0123456789abcdef"},
         })
         open_message()
         play(1)
         equal(State.scene, "boss_message", "scene")
         assert(connections[1], "no connection")
         connections[1]:accept()
         play(0.1)
         assert(connections[1]:last_request():find("900", 1, true), "the score isn't sent")
      end)
   end,

   ["after a live reload it goes on, and a press still silences the Boss"] = function()
      with_message(function()
         play(1.5)
         H.copy_plain_data(State.boss_message)
         H.reload_audio()
         local calls = H.record_sounds(function()
            play(0.5)
            equal(State.scene, "boss_message", "scene after the reload")
            press({button = true})
         end)
         equal(H.count_calls(calls, "synth.stop"), 1, "stops")
         assert_title("after the press")
      end)
   end,

   ["a sound that has been left out needs no stop"] = function()
      H.new_game()
      equal(#H.record_sounds(function() Audio.stop(nil) end), 0, "calls")
   end,
}
