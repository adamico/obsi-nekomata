local Config = require("src.config")
local Game = require("tests.whole_game")
local H = require("tests.helper")
local Network = require("tests.scripted_network")
local equal, play, press = H.equal, Game.play, Game.press

local ARROWS = {"up", "up", "down", "down", "left", "right", "left", "right"}
local LEFT_SHOOTER, RIGHT_SHOOTER = {x = 84, y = 40}, {x = 236, y = 40}
local SHOOTERS = {LEFT_SHOOTER, RIGHT_SHOOTER, LEFT_SHOOTER, RIGHT_SHOOTER}

---@param run fun()
---@param max_wave integer? the last unlocked Wave, 1 by default
local function with_game(run, max_wave)
   Network.with(function()
      Game.start({version = Config.RULES_VERSION, max_wave = max_wave or 1})
      run()
   end)
end

---@param names string[] in PressedInputs, each in a step of its own
---@param pause number? seconds after each one
local function press_all(names, pause)
   for _, name in ipairs(names) do
      press({[name] = true})
      play(pause or 0)
   end
end

---@param place {x: number, y: number}
local function tap(place)
   press({button = true, tap = {x = place.x, y = place.y}})
end

---@param places {x: number, y: number}[]
local function tap_all(places)
   for _, place in ipairs(places) do tap(place) end
end

---@param scene string
---@param what string
local function assert_scene(scene, what)
   equal(State.scene, scene, "scene "..what)
end

return {
   ["the arrows of the Secret Code and the button open the Boss Message"] = function()
      with_game(function()
         press_all(ARROWS)
         assert_scene("title", "before the button")
         press({button = true})
         assert_scene("boss_message", "after the button")
         equal(State.posting_panel, nil, "panel for Posting")
      end)
   end,

   ["the arrows can be pressed slowly, and with more of the first one"] = function()
      with_game(function()
         press_all({"up", "up", "up"})
         press_all(ARROWS, 15)
         press({button = true})
         assert_scene("boss_message", "after the button")
      end)
   end,

   ["a wrong key starts the Secret Code over"] = function()
      with_game(function()
         press_all({"up", "up", "down", "down", "left", "right", "right", "left", "right"})
         press({button = true})
         assert_scene("title", "after a wrong key")
         assert(State.posting_panel, "the button doesn't do what it always does")
      end)
      with_game(function()
         press_all({"up", "up", "down", "left"})
         press_all(ARROWS)
         press({button = true})
         assert_scene("boss_message", "after the whole code")
      end)
   end,

   ["with Play selected, the button starts a Run in the middle of the Secret Code"] = function()
      with_game(function()
         press_all({"up", "up"})
         press({button = true})
         assert_scene("game_play", "after the button")
      end)
   end,

   ["the chosen Wave stays the same after the Secret Code"] = function()
      for _, case in ipairs({
         {chosen = 1, last = 1}, {chosen = 1, last = 5}, {chosen = 3, last = 5}, {chosen = 5, last = 5},
      }) do
         with_game(function()
            for _ = 2, case.chosen do press({right = true}) end
            press_all(ARROWS)
            press({button = true})
            assert_scene("boss_message", "after the button")
            equal(State.selected_wave, case.chosen, "Wave "..case.chosen.." of "..case.last)
         end, case.last)
      end
   end,

   ["the menu moves and sounds as always during the Secret Code"] = function()
      with_game(function()
         local calls = H.record_sounds(function() press_all(ARROWS, 0.1) end)
         equal(H.sound_names(calls), "menu_move menu_move menu_move menu_move", "sounds")
         assert(Game.shows(Game.HIGH_SCORES_TEXT), "High scores isn't selected")
      end, 5)
   end,

   ["with High scores selected, taps on the two Shooters open the Boss Message"] = function()
      with_game(function()
         press({down = true})
         tap_all({LEFT_SHOOTER, RIGHT_SHOOTER, LEFT_SHOOTER})
         assert_scene("title", "before the last tap")
         tap(RIGHT_SHOOTER)
         assert_scene("boss_message", "after the last tap")
      end)
   end,

   ["a tap near a Shooter counts"] = function()
      with_game(function()
         press({down = true})
         tap_all({{x = 70, y = 26}, {x = 250, y = 54}, {x = 98, y = 54}, {x = 222, y = 26}})
         assert_scene("boss_message", "after the last tap")
      end)
   end,

   ["a tap elsewhere or a key starts the taps over"] = function()
      for what, wrong in pairs({
         elsewhere = function() tap({x = 160, y = 40}) end,
         ["the same Shooter"] = function() tap(LEFT_SHOOTER) end,
         ["a key"] = function() press({down = true}) end,
      }) do
         with_game(function()
            press({down = true})
            tap_all({LEFT_SHOOTER, RIGHT_SHOOTER, LEFT_SHOOTER})
            wrong()
            tap(RIGHT_SHOOTER)
            assert_scene("title", "after "..what)
            press({down = true})
            tap_all(SHOOTERS)
            assert_scene("boss_message", "after all taps following "..what)
         end)
      end
   end,

   ["with Play selected, a tap on a Shooter starts a Run"] = function()
      with_game(function()
         tap(LEFT_SHOOTER)
         assert_scene("game_play", "after the tap")
      end)
   end,

   ["the last button of the arrows isn't a tap"] = function()
      with_game(function()
         press_all(ARROWS)
         tap({x = 160, y = 40})
         assert_scene("title", "after a tap")
      end)
   end,

   ["what is pressed in the panel for Posting isn't part of the Secret Code"] = function()
      with_game(function()
         press({down = true})
         press({button = true})
         assert(State.posting_panel, "no panel")
         press_all(ARROWS)
         assert(State.posting_panel, "the panel has closed")
         press({button = true})
         assert_scene("title", "in the panel")
         equal(State.posting_panel, nil, "panel after the answer")
      end)
      with_game(function()
         press_all(ARROWS)
         tap({x = 50, y = 230})
         assert(State.posting_panel, "no panel")
         press({right = true})
         press({button = true})
         equal(State.posting_panel, nil, "panel after the answer")
         press({button = true})
         assert_scene("title", "after the panel")
      end)
   end,

   ["after 20 seconds without a press, the Attract Mode starts and the Secret Code is forgotten"] = function()
      with_game(function()
         press_all({"up", "up", "down", "down"})
         play(20.1)
         assert_scene("attract", "after 20 seconds")
         press({up = true})
         assert_scene("title", "after a press")
         press_all({"left", "right", "left", "right"})
         press({down = true})
         press({button = true})
         assert_scene("title", "after the rest of the code")
      end)
      with_game(function()
         press({down = true})
         tap_all({LEFT_SHOOTER, RIGHT_SHOOTER})
         play(20.1)
         press({up = true})
         press({down = true})
         tap_all({LEFT_SHOOTER, RIGHT_SHOOTER})
         assert_scene("title", "after the other half of the taps")
      end)
   end,
}
