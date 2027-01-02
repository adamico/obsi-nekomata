local Achievements = require("src.achievements")
local Audio = require("src.audio")
local Fsm = require("src.fsm")
local Identity = require("src.identity")
local Input = require("src.input")
local Leaderboard = require("src.leaderboard")
local LetterPicker = require("src.letter_picker")
local Online = require("src.online")
local Question = require("src.question")
local Stars = require("src.stars")
local Timers = require("src.timers")
local View = require("src.view")
local Waves = require("src.waves")

local GameOver = {}

local BUTTON_DELAY = 0.75
local TITLE_AREA = {x = 0, y = 206, w = 160, h = 34}
local HINT_Y = 224
local TITLE_HINT_AREA = {x = TITLE_AREA.x, y = HINT_Y, w = TITLE_AREA.w, h = 12}
local RESTART_HINT_AREA = {x = TITLE_AREA.x + TITLE_AREA.w, y = HINT_Y, w = 160, h = 12}

---@class EndScreen the game over screen
---@field state "start"|"asking"|"picking"|"results"
---@field rank integer? the run's place in the high scores
---@field timers {delay: number?} delay runs until the screen takes the button
---@field question Question? while asking
---@field picker LetterPicker? while picking

---Posts the run's score, or keeps it until it can be posted.
local function post_run()
   local game, identity = assert(State.game), State.identity
   if game.score <= 0 or not identity.posting then return end
   Online.post(State.online, identity, {
      score = game.score, start_wave = game.start_wave, wave = game.wave, seconds = math.floor(game.seconds),
   })
end

local machine = Fsm.new("ask:start>asking,pick:start|asking|results>picking,show:start|asking|picking>results", {
   asking = function(screen) screen.question = Question.about_posting() end,
   picking = function(screen, from)
      if from == "results" then screen.timers.delay = BUTTON_DELAY end
      screen.picker = LetterPicker.new(State.identity)
      post_run()
   end,
   results = function(screen)
      screen.timers.delay = BUTTON_DELAY
      post_run()
   end,
})

---@return boolean whether the score can't be posted before the player picks letters
local function needs_letters()
   local identity = State.identity
   return State.game.score > 0 and identity.posting == true and not Identity.can_post(identity)
end

---Goes on with what is still missing before the score can be posted.
---@param screen EndScreen
local function advance(screen)
   local identity = State.identity
   if State.game.score <= 0 or identity.posting == false then
      machine:send(screen, "show")
   elseif identity.posting == nil then
      machine:send(screen, "ask")
   else
      machine:send(screen, needs_letters() and "pick" or "show")
   end
end

function GameOver.enter()
   Audio.stop_charge()
   Achievements.skip_notices()
   if State.game.rank == 1 then
      Audio.play_jingle("new_record", {name = "game_over", section = "loop"})
   else
      Audio.play_song("game_over", "intro")
   end
   Stars.calm(State.sky)
   State.online.posted = nil
   State.end_screen = {state = "start", rank = State.game.rank, timers = {delay = BUTTON_DELAY}}
   advance(State.end_screen)
end

---@type table<string, fun(screen: EndScreen, pressed: PressedInputs)> by the screen's state
local UPDATES = {
   asking = function(screen, pressed)
      local answer = Question.update(screen.question, pressed)
      if answer == nil then return end
      if answer then Identity.answer(State.identity, true) else Online.stop_posting(State.online) end
      advance(screen)
   end,
   picking = function(screen, pressed)
      local letters = LetterPicker.update(screen.picker, pressed)
      if not letters then return end
      Identity.sign(State.identity, letters)
      machine:send(screen, "show")
   end,
   results = function(_, pressed)
      if pressed.up or Input.tapped(pressed, TITLE_AREA) then
         State.next_scene = "title"
      elseif pressed.button then
         State.next_scene = "game_play"
      end
      if State.next_scene then Audio.play("menu_confirm") end
   end,
}

---@param dt number
function GameOver.update(dt)
   Stars.update(State.sky, dt)
   local screen, pressed = assert(State.end_screen), State.input.pressed
   Timers.update(screen, dt)
   if screen.state == "results" and needs_letters() then machine:send(screen, "pick") end
   if not Timers.active(screen, "delay") then
      UPDATES[screen.state](screen, pressed)
   elseif pressed.button and screen.state ~= "results" then
      screen.timers.delay = BUTTON_DELAY
   end
end

local function draw_hint()
   if State.input.by_touch then
      View.text_middle("Tap here: title", TITLE_HINT_AREA, gfx.COLOR_WHITE)
      View.text_middle("Tap elsewhere: restart", RESTART_HINT_AREA, gfx.COLOR_WHITE)
   else
      View.text_center("Up: title   Button: restart", HINT_Y, gfx.COLOR_WHITE)
   end
end

local function draw_results()
   local posted = State.online.posted
   if posted then
      local best = posted.score > State.game.score and "   Best: "..posted.score or ""
      View.text_center("Online rank: "..posted.rank..best, 108, gfx.COLOR_YELLOW)
   end
   Leaderboard.draw(State.records, 142, State.end_screen.rank)
   draw_hint()
end

---@param names string[] of the achievements that the Run unlocked
local function draw_unlocked(names)
   if #names == 0 then return end
   local text = #names == 1 and "Achievement unlocked: "..names[1] or #names.." achievements unlocked"
   View.text_center(text, 92, gfx.COLOR_YELLOW)
end

function GameOver.draw()
   local game, screen = assert(State.game), assert(State.end_screen)
   local record, ready = screen.rank == 1, not Timers.active(screen, "delay")
   Stars.draw_sky(State.sky)
   View.text_center("Game over", 14, gfx.COLOR_RED, 2)
   View.text_center("Score: "..game.score, 60, record and gfx.COLOR_YELLOW or gfx.COLOR_GREEN)
   if record and View.blink(1) then View.text_center("New record!", 44, gfx.COLOR_YELLOW) end
   local best_combo = game.best_combo > 0 and "x"..game.best_combo or "---"
   View.text_center(
      "Wave "..game.wave.."   Cycle "..Waves.cycle(game.wave).."   Best combo: "..best_combo, 76, gfx.COLOR_WHITE
   )
   draw_unlocked(game.unlocked)
   if screen.state == "asking" then
      Question.draw(screen.question, ready)
   elseif screen.state == "picking" then
      LetterPicker.draw(screen.picker, ready)
   else
      draw_results()
   end
end

return GameOver
