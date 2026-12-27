local Attract = require("src.attract")
local Audio = require("src.audio")
local Config = require("src.config")
local Game = require("tests.whole_game")
local H = require("tests.helper")
local Network = require("tests.scripted_network")
local Stars = require("src.stars")
local equal, play, press = H.equal, Game.play, Game.press

local TITLE_TEXT, SCORES_TEXT = "> Play: ", "> High scores <"
local LIST = "list\nentry\t1\tNEK\t48000"

---@type table<string, PressedInputs>
local PRESSES = {
   button = {button = true}, tap = {button = true, tap = {x = 160, y = 100}},
   up = {up = true}, down = {down = true}, left = {left = true}, right = {right = true},
}

---@param acts table<string, Act> all that the loop has in this test
---@param run fun()
local function with_acts(acts, run)
   H.with_patched(Attract, {ACTS = acts}, run)
end

---@param run fun(connections: ScriptedConnection[])
---@param saved table<string, any>?
local function with_game(run, saved)
   Network.with(function(connections)
      Game.start(saved)
      run(connections)
   end)
end

---@param run fun(connections: ScriptedConnection[])
---@param saved table<string, any>?
local function with_bare_loop(run, saved)
   with_acts({}, function() with_game(run, saved) end)
end

---@param what string
local function assert_title(what)
   equal(State.scene, "title", "scene "..what)
   assert(Game.shows(TITLE_TEXT), "Play isn't selected "..what)
end

---@param what string
local function assert_high_scores(what)
   equal(State.scene, "attract", "scene "..what)
   assert(Game.shows(SCORES_TEXT), "no High Scores "..what)
end

---@param name string
---@param log string[] what happens to the act, oldest first
---@param seconds number
---@return Act
local function fake_act(name, log, seconds)
   local left
   return {
      enter = function()
         left = seconds
         log[#log + 1] = name
         Stars.rush(State.sky)
      end,
      update = function(dt)
         left = left - dt
         return left > 0.001
      end,
      draw = function() gfx.text("act "..name, 0, 0, gfx.COLOR_WHITE) end,
      leave = function() log[#log + 1] = name.." left" end,
   }
end

return {
   ["after 20 seconds without a press the High Scores show for 8 seconds, then the title, and so on"] = function()
      with_bare_loop(function()
         for round = 1, 3 do
            play(19.9)
            assert_title("before 20 seconds, round "..round)
            play(0.2)
            assert_high_scores("after 20 seconds, round "..round)
            play(7.8)
            assert_high_scores("before 8 seconds, round "..round)
            play(0.1)
            assert_title("after 8 seconds, round "..round)
         end
      end)
   end,

   ["it starts from either line of the menu, and every press starts the count again"] = function()
      for name, pressed in pairs(PRESSES) do
         if name ~= "button" and name ~= "tap" then
            with_bare_loop(function()
               play(19.5)
               press(pressed)
               play(19.5)
               equal(State.scene, "title", "scene 19.5 seconds after "..name)
               play(1)
               assert_high_scores("20 seconds after "..name)
            end)
         end
      end
   end,

   ["moving the mouse doesn't start the count again"] = function()
      with_bare_loop(function()
         local x = 0
         H.with_patched(input, {
            mouse = function()
               x = x + 1
               return x % 400, 100
            end,
         }, function() play(20.1) end)
         assert_high_scores("with a moving mouse")
         H.with_patched(input, {mouse = function() return 5, 5 end}, function() play(1) end)
         assert_high_scores("after the mouse has moved")
      end)
   end,

   ["it never starts while the posting panel is open, and counts from zero once it closes"] = function()
      with_bare_loop(function()
         press({down = true})
         press({button = true})
         assert(State.posting_panel, "no posting panel")
         play(60)
         equal(State.scene, "title", "scene with the panel")
         assert(State.posting_panel, "the panel has closed")
         press({right = true})
         press({button = true})
         equal(State.posting_panel, nil, "panel after the answer")
         play(19.5)
         equal(State.scene, "title", "scene 19.5 seconds after the panel")
         play(1)
         assert_high_scores("20 seconds after the panel")
      end)
   end,

   ["it never starts from the game over screen"] = function()
      with_bare_loop(function()
         press({button = true})
         H.lose_ship(State.game)
         play(60)
         equal(State.scene, "game_over", "scene")
      end)
   end,

   ["any press brings the title back with Play and the chosen Wave, and does nothing else"] = function()
      for name, pressed in pairs(PRESSES) do
         with_bare_loop(function()
            press({right = true})
            press({right = true})
            press({down = true})
            play(21)
            assert_high_scores("before "..name)
            equal(H.sound_names(H.record_sounds(function() press(pressed) end)), "", "sounds of "..name)
            assert_title("after "..name)
            equal(State.selected_wave, 3, "Wave after "..name)
            play(1)
            assert_title("a second after "..name)
            press({button = true})
            equal(State.scene, "game_play", "scene after a second press")
         end, {version = Config.RULES_VERSION, max_wave = 5})
      end
   end,

   ["the High Scores look like the title's own, without the button for Posting"] = function()
      with_bare_loop(function()
         press({down = true})
         assert(Game.shows("Posting"), "no button on the title")
         local own = Game.texts():gsub("Posting[^\n]*\n", "")
         play(20.1)
         assert_high_scores("after 20 seconds")
         equal(Game.texts(), own, "texts")
      end)
   end,

   ["the title Song plays on through the loop and a press"] = function()
      with_bare_loop(function()
         play(1)
         local calls = H.record_sounds(function()
            play(77)
            press({button = true})
            assert_title("after a press")
            play(1)
         end)
         equal(#calls, 0, "sounds and Songs that start or stop")
      end)
   end,

   ["an act is silent but for the title Song, and the title has its sounds back after a round or a press"] = function()
      local act = {
         enter = function() Audio.play_jingle("get_ready") end,
         update = function()
            Audio.play("hit")
            Audio.play_song("boss", "steady")
            return true
         end,
         draw = function() end,
         leave = function() Audio.play("hit") end,
      }
      with_acts({tutorial = act}, function()
         with_game(function()
            play(1)
            local calls = H.record_sounds(function()
               play(25)
               press({button = true})
               assert_title("after a press in the act")
            end)
            equal(#calls, 0, "sounds and Songs that start or stop")
            equal(H.sound_names(H.record_sounds(function() press({down = true}) end)), "menu_move", "after a press")
         end)
      end)
      with_bare_loop(function()
         play(28.2)
         assert_title("after a round")
         equal(H.sound_names(H.record_sounds(function() press({down = true}) end)), "menu_move", "after a round")
      end)
   end,

   ["the online list is asked for once each time the Attract Mode starts, even without an answer"] = function()
      with_bare_loop(function(connections)
         play(20.1)
         equal(#connections, 1, "connections at the start")
         connections[1]:fail()
         play(120)
         equal(#connections, 1, "connections over several rounds")
         press({up = true})
         play(60)
         equal(#connections, 2, "connections after a press")
      end)
   end,

   ["the online list isn't asked for when it is fresh"] = function()
      with_bare_loop(function(connections)
         play(20.1)
         connections[1]:accept()
         play(0)
         connections[1]:answer(LIST)
         play(0)
         assert(Game.shows("NEK 48000"), "the list isn't shown")
         connections[1]:finish(true)
         for _ = 1, 3 do
            press({up = true})
            play(60)
         end
         equal(#connections, 1, "connections")
      end)
   end,

   ["a list that didn't come just before the start is asked for once more, after the pause"] = function()
      with_bare_loop(function(connections)
         press({down = true})
         play(14)
         connections[1]:fail()
         play(100)
         equal(#connections, 2, "connections")
         connections[2]:fail()
         play(100)
         equal(#connections, 2, "connections without another answer")
      end)
   end,

   ["the loop goes on after a live reload"] = function()
      with_bare_loop(function()
         play(24)
         for name, value in pairs(State.attract) do
            assert(type(value) ~= "function" and type(value) ~= "userdata", name.." isn't plain data")
         end
         package.loaded["src.attract"] = nil
         local reloaded = require("src.attract")
         package.loaded["src.attract"] = Attract
         reloaded.ACTS = {}
         H.with_patched(Attract, reloaded, function()
            assert_high_scores("after the reload")
            play(4.2)
            assert_title("after the High Scores")
            play(20)
            assert_high_scores("in the next round")
         end)
      end)
   end,

   ["the acts take turns before the High Scores, and a press starts again from the first"] = function()
      local log = {}
      local acts = {tutorial = fake_act("tutorial", log, 3), demo = fake_act("demo", log, 5)}
      with_acts(acts, function()
         with_game(function()
            for _ = 1, 2 do
               for _, act in ipairs({{name = "tutorial", seconds = 3}, {name = "demo", seconds = 5}}) do
                  play(20.1)
                  assert(Game.shows("act "..act.name), "no "..act.name)
                  play(act.seconds)
                  assert_high_scores("after the "..act.name)
                  play(8)
                  assert_title("after the "..act.name)
               end
            end
            play(21)
            press({up = true})
            assert_title("after a press in the tutorial")
            equal(State.sky.target_speed, 1, "speed of the sky")
            play(21)
            assert(Game.shows("act tutorial"), "a press in an act doesn't start again")
            play(12)
            assert_title("after the tutorial")
            press({down = true})
            play(21)
            assert(Game.shows("act tutorial"), "a press on the title doesn't start again")
         end)
      end)
      equal(table.concat(log, ", "), "tutorial, tutorial left, demo, demo left, tutorial, tutorial left, "
         .."demo, demo left, tutorial, tutorial left, tutorial, tutorial left, tutorial")
   end,

   ["the real Tutorial and the real Demo take turns before the High Scores, round after round"] = function()
      with_game(function()
         for round = 1, 2 do
            for _, act in ipairs({{name = "tutorial", text = "Tap"}, {name = "demo", text = "Demo"}}) do
               local what = "of the "..act.name.." in round "..round
               assert_title("before the start "..what)
               play(20.1)
               equal(State.scene, "attract", "scene at the start "..what)
               equal(State.attract.state, act.name, "state at the start "..what)
               equal(State.game.kind, act.name, "game "..what)
               assert(Game.shows(act.text), "no text "..what)
               Game.play_until(function() return State.attract.state ~= act.name end, 30)
               assert_high_scores("at the end "..what)
               play(8)
            end
         end
         assert_title("after two rounds")
      end)
   end,

   ["a turn without an act is skipped"] = function()
      local log = {}
      with_acts({demo = fake_act("demo", log, 5)}, function()
         with_game(function() play(34 * 3) end)
      end)
      equal(table.concat(log, ", "), "demo, demo left, demo, demo left, demo, demo left")
   end,
}
