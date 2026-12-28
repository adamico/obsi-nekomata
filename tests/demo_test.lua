local Attract = require("src.attract")
local Config = require("src.config")
local DemoScene = require("tests.demo_scene")
local Game = require("tests.whole_game")
local H = require("tests.helper")
local View = require("src.view")
local WaveFsm = require("src.wave_fsm")
local equal, play, press, with_demo = H.equal, Game.play, Game.press, DemoScene.with_demo

local POWERUPS = {"rapid_fire", "piercing", "shield"}

---@return boolean
local function shows_demo()
   return State.scene == "attract" and Game.shows("Demo")
end

---Plays on with a ship that is never destroyed and a Wave that is never cleared.
---@param seconds number
local function fight_on(seconds)
   local game = assert(State.game)
   local entering = Game.play_until(function() return game.formation_ready end, 5)
   game.player.health = math.huge
   WaveFsm.hold_waves_open(game)
   play(seconds - entering)
end

local function clear_wave()
   H.empty_wave(State.game)
   play(0)
end

---@return string kinds of the powerups in the side panel
local function shown_powerups()
   local shown = {}
   for _, kind in ipairs(POWERUPS) do
      for _, call in ipairs(H.matching(H.record_draws(Game.draw), {sprite = kind})) do
         if call.x >= View.RIGHT_PANEL.x then shown[#shown + 1] = kind end
      end
   end
   return table.concat(shown, " ")
end

---@param seconds number
---@return boolean
local function blinks(seconds)
   local shown, hidden = false, false
   for _ = 1, seconds * 60 do
      play(0)
      if Game.shows("Press the button") then shown = true else hidden = true end
   end
   return shown and hidden
end

---Reloads the Demo and its bot, with nothing left of their memory but plain data.
local function reload_demo()
   State.attract.demo = H.copy_plain_data(State.attract.demo)
   Attract.ACTS.demo = H.reloaded("src.scenes.demo", "src.bot")
end

---@param seconds number
---@return string log of the ship and the score, ten times a second
local function log_demo(seconds)
   local log = {}
   for _ = 1, seconds * 10 do
      play(0.1)
      local game = State.game
      log[#log + 1] = game and string.format("%.3f %d", game.player.x, game.score) or "over"
   end
   return table.concat(log, "\n")
end

return {
   ["the Demo comes between the title and the High Scores, round after round"] = function()
      with_demo(function()
         for round = 1, 2 do
            assert(shows_demo(), "no Demo in round "..round)
            Game.play_until(function() return Game.shows(Game.HIGH_SCORES_TEXT) end, 28, 0.5)
            play(8.1)
            assert(Game.shows(Game.TITLE_TEXT), "no title in round "..round)
            play(20)
         end
      end)
   end,

   ["the Enemies of Wave 5 fly in at once, without a wave message"] = function()
      with_demo(function()
         assert(not Game.shows("Game start!") and not Game.shows("Prepare for"), "a wave message")
         assert(#State.game.enemies > 0, "no Enemy after a tenth of a second")
         equal(H.panel_value(Game.draw, "Wave"), "5", "Wave")
         equal(H.panel_value(Game.draw, "Cycle"), "1", "Cycle")
         equal(H.panel_value(Game.draw, "Score"), "0", "score")
         Game.play_until(function() return State.game.formation_ready end, 5)
         equal(#State.game.enemies, 26, "Enemies")
      end)
   end,

   ["Wave 5, Wave 8 and the Boss take turns, also after a press"] = function()
      with_demo(function()
         for i, wave in ipairs({"5", "8", "10", "5", "8"}) do
            equal(H.panel_value(Game.draw, "Wave"), wave, "Wave of Demo "..i)
            assert(#State.game.enemies > 0, "no Enemy in Demo "..i)
            if i == 2 then
               clear_wave()
               play(8.1 + 20)
            else
               press({button = true})
               play(20.1)
            end
         end
      end)
   end,

   ["the ship starts with another powerup than last time, also after a press"] = function()
      with_demo(function()
         local seen, last = {}, nil
         for i = 1, 12 do
            local shown = shown_powerups()
            assert(shown ~= "" and not shown:find(" "), "powerups of Demo "..i..": "..shown)
            assert(shown ~= last, "twice in a row: "..shown)
            seen[shown], last = true, shown
            press({button = true})
            play(20.1)
         end
         for _, kind in ipairs(POWERUPS) do assert(seen[kind], kind.." never came") end
      end)
   end,

   ["the ship turns, fires and scores by itself"] = function()
      with_demo(function()
         local turns, dir = 0, State.game.player.dir
         Game.play_until(function()
            if State.game.player.dir ~= dir then turns, dir = turns + 1, State.game.player.dir end
            return tonumber(H.panel_value(Game.draw, "Score")) > 0 and turns >= 3
         end, 15)
      end)
   end,

   ["\"Demo\" and a blinking \"Press the button\" are over the field"] = function()
      with_demo(function()
         assert(blinks(2), "Press the button doesn't blink")
         assert(Game.shows("Demo"), "no Demo")
      end)
   end,

   ["any press brings the title back, and the sky is calm there"] = function()
      for name, pressed in pairs({
         button = {button = true}, tap = {button = true, tap = {x = 160, y = 100}}, arrow = {left = true},
      }) do
         with_demo(function()
            play(3)
            press(pressed)
            equal(State.scene, "title", "scene after "..name)
            assert(Game.shows(Game.TITLE_TEXT), "Play isn't selected after "..name)
            equal(State.selected_wave, 1, "Wave after "..name)
            equal(State.sky.target_speed, 1, "speed of the sky after "..name)
            press({button = true})
            equal(State.scene, "game_play", "scene after a second press")
            equal(State.game.kind, "run", "game after a second press")
         end)
      end
   end,

   ["it ends 25 seconds after the first Enemy has flown in"] = function()
      with_demo(function()
         fight_on(24.7)
         assert(shows_demo(), "over too early")
         play(0.3)
         assert(Game.shows(Game.HIGH_SCORES_TEXT), "still on after 25 seconds")
      end)
   end,

   ["it ends when the Wave is cleared, before the message about the next one"] = function()
      with_demo(function()
         play(5)
         clear_wave()
         assert(Game.shows(Game.HIGH_SCORES_TEXT), "no High Scores")
         equal(State.sky.target_speed, 1, "speed of the sky")
      end)
   end,

   ["it ends once the ship's destruction is over, without a game over screen"] = function()
      with_demo(function()
         DemoScene.lose_ship()
         play(Config.SHIP_DESTRUCTION.duration - 0.1)
         assert(shows_demo(), "the destruction is cut short")
         play(0.2)
         assert(Game.shows(Game.HIGH_SCORES_TEXT), "no High Scores")
      end)
   end,

   ["a destruction that has begun plays to its end after the 25 seconds"] = function()
      with_demo(function()
         fight_on(24.7)
         DemoScene.lose_ship()
         play(Config.SHIP_DESTRUCTION.duration - 0.1)
         assert(shows_demo(), "the destruction is cut short")
         play(0.2)
         assert(Game.shows(Game.HIGH_SCORES_TEXT), "no High Scores")
      end)
   end,

   ["records, unlocked Waves, the Unsent Score and the save stay the same, even with a new best score"] = function()
      for name, finish in pairs({clearing = clear_wave, destruction = DemoScene.lose_ship}) do
         with_demo(function()
            State.identity = {posting = true, letters = "NEK", id = ("0123456789abcdef"):rep(2)}
            State.online.unsent = {score = 450, start_wave = 1, wave = 3, seconds = 60}
            local before = H.what_lasts()
            State.game.score = 99999
            equal(H.panel_value(Game.draw, "Best"), "500", "best score")
            finish()
            Game.play_until(function() return Game.shows(Game.HIGH_SCORES_TEXT) end, 3)
            equal(H.what_lasts(), before, "after the "..name)
         end, nil, {version = Config.RULES_VERSION, scores = {500, 400, 300, 200, 100}, max_wave = 5})
      end
   end,

   ["the title Song plays on through every end of it, without sound effects"] = function()
      for name, finish in pairs({
         clearing = clear_wave, destruction = DemoScene.lose_ship, press = function() press({button = true}) end,
      }) do
         with_demo(function()
            local calls = H.record_sounds(function()
               play(8)
               finish()
               play(2)
            end)
            equal(#calls, 0, "sounds and Songs that start or stop with the "..name)
         end)
      end
   end,

   ["a live reload in the middle of the fight changes nothing"] = function()
      local logs = {}
      for i, reload in ipairs({function() end, reload_demo}) do
         with_demo(function()
            play(8)
            reload()
            logs[i] = log_demo(18)
         end)
      end
      assert(logs[1]:find("over"), "the Demo doesn't end")
      equal(logs[2], logs[1], "the rest of the fight")
   end,

   ["a live reload during the ship's destruction doesn't cut it short"] = function()
      with_demo(function()
         DemoScene.lose_ship()
         play(0.5)
         reload_demo()
         play(Config.SHIP_DESTRUCTION.duration - 0.6)
         assert(shows_demo(), "the destruction is cut short")
         play(0.2)
         assert(Game.shows(Game.HIGH_SCORES_TEXT), "no High Scores")
      end)
   end,
}
