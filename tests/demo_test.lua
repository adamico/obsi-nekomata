local Attract = require("src.attract")
local Bullet = require("src.bullet")
local Config = require("src.config")
local Game = require("tests.whole_game")
local H = require("tests.helper")
local Network = require("tests.scripted_network")
local Player = require("src.player")
local View = require("src.view")
local equal, play, press = H.equal, Game.play, Game.press

local TITLE_TEXT, SCORES_TEXT = "> Play: ", "> High scores <"
local POWERUPS = {"rapid_fire", "piercing", "shield"}

---Leaves the title of a new game alone until the Demo has just started.
---@param run fun()
---@param saved table<string, any>?
local function with_demo(run, saved)
   H.with_patched(Attract, {ACTS = {demo = Attract.ACTS.demo}}, function()
      Network.with(function()
         math.randomseed(70)
         Game.start(saved)
         play(20.1)
         run()
      end)
   end)
end

---@return boolean
local function shows_demo()
   return State.scene == "attract" and Game.shows("Demo")
end

---Plays on with a ship that is never destroyed and a Wave that is never cleared.
---@param seconds number
local function fight_on(seconds)
   local game = State.game
   local entering = Game.play_until(function() return game.formation_ready end, 5)
   game.player.health = math.huge
   game.spawn_queue = {{timers = {delay = math.huge}}}
   play(seconds - entering)
end

local function clear_wave()
   for _, e in ipairs(State.game.enemies) do e.dead = true end
   State.game.spawn_queue = {}
   play(0)
end

local function hit_last_health()
   local ship = State.game.player
   Game.play_until(function() return Player.is_in_play(ship) end, 5)
   ship.health, ship.timers.invincible = 1, 0
   State.game.shield = nil
   Bullet.spawn(ship.x, ship.y, "normal", "enemy")
   play(0)
end

---@return DrawCall[] calls that draw the screen
local function draws()
   return H.record_draws(Game.draw)
end

---@param label string in a side panel
---@return string value the text under it
local function panel_value(label)
   local calls = draws()
   for i, call in ipairs(calls) do
      if call.text == label then return calls[i + 1].text end
   end
   error("no "..label)
end

---@return string kinds of the powerups in the side panel
local function shown_powerups()
   local shown = {}
   for _, kind in ipairs(POWERUPS) do
      for _, call in ipairs(H.matching(draws(), {sprite = kind})) do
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

return {
   ["the Demo comes between the title and the High Scores, round after round"] = function()
      with_demo(function()
         for round = 1, 2 do
            assert(shows_demo(), "no Demo in round "..round)
            Game.play_until(function() return Game.shows(SCORES_TEXT) end, 28)
            play(8.1)
            assert(Game.shows(TITLE_TEXT), "no title in round "..round)
            play(20)
         end
      end)
   end,

   ["the Enemies of Wave 5 fly in at once, without a wave message"] = function()
      with_demo(function()
         assert(not Game.shows("Game start!") and not Game.shows("Prepare for"), "a wave message")
         assert(#State.game.enemies > 0, "no Enemy after a tenth of a second")
         equal(panel_value("Wave"), "5", "Wave")
         equal(panel_value("Cycle"), "1", "Cycle")
         equal(panel_value("Score"), "0", "score")
         Game.play_until(function() return State.game.formation_ready end, 5)
         equal(#State.game.enemies, 26, "Enemies")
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
            return tonumber(panel_value("Score")) > 0 and turns >= 3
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
            assert(Game.shows(TITLE_TEXT), "Play isn't selected after "..name)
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
         assert(Game.shows(SCORES_TEXT), "still on after 25 seconds")
      end)
   end,

   ["it ends when the Wave is cleared, before the message about the next one"] = function()
      with_demo(function()
         play(5)
         clear_wave()
         assert(Game.shows(SCORES_TEXT), "no High Scores")
         equal(State.sky.target_speed, 1, "speed of the sky")
      end)
   end,

   ["it ends once the ship's destruction is over, without a game over screen"] = function()
      with_demo(function()
         hit_last_health()
         play(Config.SHIP_DESTRUCTION.duration - 0.1)
         assert(shows_demo(), "the destruction is cut short")
         play(0.2)
         assert(Game.shows(SCORES_TEXT), "no High Scores")
      end)
   end,

   ["a destruction that has begun plays to its end after the 25 seconds"] = function()
      with_demo(function()
         fight_on(24.7)
         hit_last_health()
         play(Config.SHIP_DESTRUCTION.duration - 0.1)
         assert(shows_demo(), "the destruction is cut short")
         play(0.2)
         assert(Game.shows(SCORES_TEXT), "no High Scores")
      end)
   end,

   ["records, unlocked Waves, the Unsent Score and the save stay the same, even with a new best score"] = function()
      for name, finish in pairs({clearing = clear_wave, destruction = hit_last_health}) do
         with_demo(function()
            State.identity = {posting = true, letters = "NEK", id = ("0123456789abcdef"):rep(2)}
            State.online.unsent = {score = 450, start_wave = 1, wave = 3, seconds = 60}
            local before = H.what_lasts()
            State.game.score = 99999
            equal(panel_value("Best"), "500", "best score")
            finish()
            Game.play_until(function() return Game.shows(SCORES_TEXT) end, 3)
            equal(H.what_lasts(), before, "after the "..name)
         end, {version = Config.RULES_VERSION, scores = {500, 400, 300, 200, 100}, max_wave = 5})
      end
   end,

   ["the title Song plays on through every end of it, without sound effects"] = function()
      for name, finish in pairs({
         clearing = clear_wave, destruction = hit_last_health, press = function() press({button = true}) end,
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
}
