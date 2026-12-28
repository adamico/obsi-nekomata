local Attract = require("src.attract")
local Config = require("src.config")
local Game = require("tests.whole_game")
local H = require("tests.helper")
local Network = require("tests.scripted_network")
local SceneAttract = require("src.scenes.attract")
local equal, play, press = H.equal, Game.play, Game.press

local TAP, HOLD, BURNOUT = "Tap", "Hold, then let go", "Too many Taps"
local PROMPT = "Press the button"

---Plays the title until the Tutorial starts. It's the only act of the loop here.
---@param run fun()
local function with_tutorial(run)
   H.with_patched(Attract, {ACTS = {tutorial = Attract.ACTS.tutorial}}, function()
      Network.with(function()
         Game.start()
         play(20)
         equal(State.scene, "attract", "scene after 20 seconds")
         run()
      end)
   end)
end

---@return boolean
local function is_on()
   return State.scene == "attract" and State.attract.state == "tutorial"
end

---Plays the Tutorial to its end.
---@param look fun(step: integer) called before the first step and after each one
---@return integer steps
local function watch(look)
   local steps = 0
   while is_on() do
      look(steps)
      play(0)
      steps = steps + 1
      assert(steps < 60 * 30, "the Tutorial doesn't end")
   end
   return steps
end

---@return string?
local function caption()
   local texts = Game.texts()
   for _, text in ipairs({BURNOUT, HOLD, TAP}) do
      if texts:find(text, 1, true) then return text end
   end
end

---@return DrawCall[]
local function draws()
   return H.record_draws(function() SceneAttract.draw() end)
end

---@return DrawCall cap the red top of the drawn button
local function button_cap()
   local caps = H.matching(draws(), {call = "circ_fill", color = gfx.COLOR_RED, r = 10})
   equal(#caps, 1, "drawn buttons")
   return caps[1]
end

---@param random fun(low: integer?, high: integer?): number what stands in for chance
---@return string log where the ship, the targets and the shots are after each step
local function log_showing(random)
   local log = {}
   H.with_patched(math, {random = random}, function()
      with_tutorial(function()
         watch(function()
            local game = assert(State.game)
            local line = {string.format("%.3f %d %s", game.player.x, game.player.dir, game.player.state)}
            for _, list in ipairs({game.enemies, game.bullets, game.powerups}) do
               for _, thing in ipairs(list) do
                  line[#line + 1] = string.format("%s %.3f %.3f", thing.kind, thing.x, thing.y)
               end
            end
            log[#log + 1] = table.concat(line, ", ")
         end)
      end)
   end)
   return table.concat(log, "\n")
end

return {
   ["the Tutorial comes between the title and the High Scores, and takes about 15 seconds"] = function()
      with_tutorial(function()
         for round = 1, 2 do
            assert(is_on(), "no Tutorial in round "..round)
            local seconds = watch(function() end) / 60
            assert(seconds > 12 and seconds < 18, "it takes "..seconds.." seconds")
            assert(Game.shows(Game.HIGH_SCORES_TEXT), "no High Scores in round "..round)
            play(8)
            equal(State.scene, "title", "scene after the High Scores")
            play(20)
         end
      end)
   end,

   ["each caption is on screen while what it describes happens"] = function()
      with_tutorial(function()
         local counted = {}
         local seen = {[TAP] = {}, [HOLD] = {}, [BURNOUT] = {}}
         local held, dir, slowest, burned_out = false, State.game.player.dir, math.huge, false
         watch(function()
            local game = assert(State.game)
            local ship = game.player
            local let_go = held and not ship.button_held
            for _, shot in ipairs(game.bullets) do
               if shot.owner == "player" and not counted[shot] then
                  counted[shot] = true
                  assert(let_go, "a shot without letting go of the button")
                  local shown = seen[caption()]
                  shown[shot.kind] = (shown[shot.kind] or 0) + 1
                  if shot.kind == "normal" then equal(ship.dir, -dir, "direction after a Tap") end
                  if shot.kind == "charged" then equal(ship.dir, dir, "direction after a Charged Release") end
               end
            end
            if ship.state == "charging" then
               equal(caption(), HOLD, "caption during a Hold")
               slowest = math.min(slowest, math.abs(ship.vx))
            end
            if ship.state == "burnout" then
               equal(caption(), BURNOUT, "caption during a Burnout")
               burned_out = true
            end
            held = ship.button_held
            if not held then dir = ship.dir end
         end)
         equal(seen[TAP].normal, 3, "shots in the first step")
         equal(seen[TAP].charged, nil, "Charged Shots in the first step")
         equal(seen[HOLD].charged, 1, "Charged Shots in the second step")
         equal(seen[HOLD].normal, nil, "normal shots in the second step")
         H.near(slowest, Config.SPEEDS.charging.speed, "speed during the Hold")
         assert(burned_out, "no Burnout")
         equal(seen[BURNOUT].charged, nil, "Charged Shots in the last step")
      end)
   end,

   ["the drawn button goes down and up with the one that flies the ship"] = function()
      with_tutorial(function()
         local up, changes, was_held = button_cap().y, 0, false
         watch(function()
            local held = State.game.player.button_held
            equal(button_cap().y > up, held, "drawn button down")
            if held ~= was_held then changes = changes + 1 end
            was_held = held
         end)
         equal(changes, 2 * (3 + 1 + 11), "times that the button goes down or up")
      end)
   end,

   ["two showings are the same, whatever chance would bring"] = function()
      local lowest = log_showing(function(low, high) return high and low or low and 1 or 0 end)
      local highest = log_showing(function(low, high) return high or low or 0.999 end)
      assert(lowest == highest, "the showings differ")
   end,

   ["the targets don't shoot, dive or drop anything, and are gone when their step ends"] = function()
      with_tutorial(function()
         local places = {}
         watch(function()
            local game = assert(State.game)
            equal(H.count_shots(game, "enemy"), 0, "enemy shots")
            equal(#game.powerups, 0, "powerups")
            equal(game.player.health, Config.PLAYER.health, "health")
            for _, e in ipairs(game.enemies) do
               local step = State.attract.tutorial.step
               places[e] = places[e] or {y = e.y, step = step}
               equal(e.y, places[e].y, "height of a target")
               equal(step, places[e].step, "step of a target")
            end
         end)
         assert(next(places), "no targets")
         equal(#State.game.enemies, 0, "targets at the end")
      end)
   end,

   ["the captions and the button stay above the targets and the ship, and there are no side panels"] = function()
      with_tutorial(function()
         watch(function(step)
            if step % 10 ~= 0 then return end
            local shown = caption()
            local lowest_text, highest_sprite = 0, math.huge
            for _, call in ipairs(draws()) do
               if call.text and call.alpha == 1 and (call.text == shown or call.y < 60) then
                  lowest_text = math.max(lowest_text, call.y + 12 * call.scale)
               elseif call.sprite and call.w >= 15 then
                  highest_sprite = math.min(highest_sprite, call.y)
               end
            end
            assert(lowest_text > 0, "no caption")
            local cap = button_cap()
            assert(cap.y - 14 > lowest_text, "the button is over the captions")
            assert(highest_sprite > cap.y + 21, "a target or the ship is at the height of the button")
         end)
      end)
      with_tutorial(function()
         play(2)
         for _, label in ipairs({"Score", "Best", "Health", "Powerups", "Combo", "Game start!"}) do
            assert(not Game.shows(label), label.." is on screen")
         end
      end)
   end,

   ["Press the button blinks near the bottom, above the ship"] = function()
      with_tutorial(function()
         local on, off = 0, 0
         watch(function(step)
            if step % 5 ~= 0 then return end
            local prompt = H.find_text(SceneAttract, PROMPT)
            if not prompt then
               off = off + 1
               return
            end
            on = on + 1
            assert(prompt.y > 160 and prompt.y + 12 < Config.PLAYER.y - 18, "prompt at "..prompt.y)
         end)
         assert(math.abs(on - off) <= 12, "it shows for "..on.." steps and not for "..off)
      end)
   end,

   ["any press brings the title back, and the Tutorial comes first again"] = function()
      local presses = {
         {button = true}, {button = true, tap = {x = 160, y = 100}}, {up = true}, {down = true}, {left = true},
         {right = true},
      }
      for i, pressed in ipairs(presses) do
         with_tutorial(function()
            play(i * 2)
            press(pressed)
            equal(State.scene, "title", "scene after press "..i)
            assert(Game.shows(Game.TITLE_TEXT), "Play isn't selected after press "..i)
            play(20)
            assert(is_on(), "no Tutorial after press "..i)
            equal(caption(), TAP, "caption after press "..i)
         end)
      end
   end,

   ["the title Song plays on, without sound effects"] = function()
      with_tutorial(function()
         local calls = H.record_sounds(function()
            watch(function() end)
            play(9)
         end)
         equal(#calls, 0, "sounds and Songs that start or stop")
      end)
   end,

   ["the scores, the unlocked Waves and the save stay as they were"] = function()
      with_tutorial(function()
         local saved = assert(neko.load())
         watch(function() end)
         equal(table.concat(State.records.scores, " "), "0 0 0 0 0", "scores")
         equal(State.records.max_wave, 1, "furthest Wave")
         equal(#State.save.unsaved, 0, "unsaved fields")
         equal(neko.load().max_wave, saved.max_wave, "saved Wave")
      end)
   end,

   ["it goes on after a live reload"] = function()
      with_tutorial(function()
         play(6)
         Attract.ACTS.tutorial = H.reloaded("src.scenes.tutorial")
         equal(caption(), HOLD, "caption after the reload")
         watch(function() end)
         assert(Game.shows(Game.HIGH_SCORES_TEXT), "no High Scores")
      end)
   end,

   ["it goes on to its end when a live reload shortens or takes away the steps to come"] = function()
      with_tutorial(function()
         play(10)
         equal(caption(), BURNOUT, "caption before the reload")
         local steps = Config.TUTORIAL.steps
         H.with_patched(Config.TUTORIAL, {steps = {steps[1], steps[2]}}, function()
            equal(caption(), HOLD, "caption after the reload")
            watch(function() end)
            assert(Game.shows(Game.HIGH_SCORES_TEXT), "no High Scores")
         end)
      end)
   end,
}
