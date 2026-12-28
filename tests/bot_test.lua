local Bot = require("src.bot")
local Clock = require("src.clock")
local Config = require("src.config")
local DemoScene = require("tests.demo_scene")
local Game = require("tests.whole_game")
local H = require("tests.helper")

local FIGHTS = {"Wave 5", "Wave 8", "the Boss"}
local SEEDS = 3
local SHORTEST_PRESS, SHORTEST_PAUSE = 0.07, 0.1
local DEMO_STEPS = math.floor(Config.DEMO.duration / Clock.STEP + 0.5)

---@alias Pilot fun(bot: Bot, game: Game): boolean whether the button is down in the next step

---@class Showing what a Demo showed
---@field steps integer until the ship was destroyed, or those of a whole Demo
---@field score integer
---@field charged_shots integer
---@field presses number[] how many seconds each one lasted
---@field pauses number[] how many seconds passed between two presses

---@param game Game
---@param counted table<table, boolean> the Charged Shots of earlier steps
---@return integer
local function count_new_charged_shots(game, counted)
   local count = 0
   for _, shot in ipairs(H.matching(game.bullets, {kind = "charged", owner = "player"})) do
      if not counted[shot] then
         counted[shot] = true
         count += 1
      end
   end
   return count
end

---@param showing Showing
---@param pilot Pilot
---@return Pilot
local function with_press_times(showing, pilot)
   local was_down, step, changed_at = false, 0, nil
   return function(bot, game)
      local down = pilot(bot, game)
      step += 1
      if down ~= was_down then
         local ended = down and showing.pauses or showing.presses
         if changed_at then ended[#ended + 1] = (step - changed_at) * Clock.STEP end
         was_down, changed_at = down, step
      end
      return down
   end
end

---@param fight integer its place in Config.DEMO.fights
---@param seed integer
---@param pilot Pilot
---@return Showing
local function show(fight, seed, pilot)
   local showing = {steps = DEMO_STEPS, charged_shots = 0, presses = {}, pauses = {}}
   H.with_patched(Bot, {is_button_down = with_press_times(showing, pilot)}, function()
      DemoScene.with_fight(fight, function()
         local game, counted, steps = assert(State.game), {}, 0
         repeat
            Game.play(0)
            steps += 1
            showing.charged_shots += count_new_charged_shots(game, counted)
            if game.state == "ship_destroyed" then showing.steps = math.min(showing.steps, steps) end
         until State.attract.state ~= "demo"
         showing.score = game.score
      end, seed)
   end)
   return showing
end

---@param fight integer
---@param pilot Pilot
---@return Showing[] by seed
local function show_all(fight, pilot)
   local showings = {}
   for seed = 1, SEEDS do showings[seed] = show(fight, seed, pilot) end
   return showings
end

---@type table<integer, Showing[]>
local bot_showings = {}

---@param fight integer
---@return Showing[] showings with the bot, the same for every test
local function show_bot(fight)
   bot_showings[fight] = bot_showings[fight] or show_all(fight, Bot.is_button_down)
   return bot_showings[fight]
end

---@param showings Showing[]
---@param field "steps"|"charged_shots"
---@return integer
local function total(showings, field)
   local sum = 0
   for _, showing in ipairs(showings) do
      sum += showing[field]
   end
   return sum
end

return {
   ["it hits Enemies in every Demo"] = function()
      for fight, name in ipairs(FIGHTS) do
         for seed, showing in ipairs(show_bot(fight)) do
            assert(showing.score > 0, "nothing hit in "..name..", seed "..seed)
         end
      end
   end,

   ["it fires a Charged Shot in every Demo of Wave 5 and the Boss, and in some of Wave 8"] = function()
      for _, fight in ipairs({1, 3}) do
         for seed, showing in ipairs(show_bot(fight)) do
            assert(showing.charged_shots > 0, "no Charged Shot in "..FIGHTS[fight]..", seed "..seed)
         end
      end
      assert(total(show_bot(2), "charged_shots") > 0, "no Charged Shot in Wave 8")
   end,

   ["it outlives a ship without a press in every Demo of Wave 5 and the Boss, and on the whole in Wave 8"] = function()
      for fight, name in ipairs(FIGHTS) do
         local played, idle = show_bot(fight), show_all(fight, function() return false end)
         assert(total(played, "steps") > total(idle, "steps"), "no longer alive than an idle ship in "..name)
         if fight ~= 2 then
            for seed, showing in ipairs(played) do
               assert(showing.steps >= idle[seed].steps, "lost before an idle ship in "..name..", seed "..seed)
            end
         end
      end
   end,

   ["its presses are no shorter and no closer together than a person's"] = function()
      for fight, name in ipairs(FIGHTS) do
         for _, showing in ipairs(show_bot(fight)) do
            assert(#showing.presses > 5, "too few presses to tell in "..name)
            for _, seconds in ipairs(showing.presses) do assert(seconds >= SHORTEST_PRESS, "a press of "..seconds) end
            for _, seconds in ipairs(showing.pauses) do assert(seconds >= SHORTEST_PAUSE, "a pause of "..seconds) end
         end
      end
   end,
}
