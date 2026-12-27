local Audio = require("src.audio")
local Bot = require("src.bot")
local Clock = require("src.clock")
local Game = require("src.game")
local H = require("tests.helper")

local WAVES = {["Wave 5"] = 5, ["Wave 8"] = 8, ["the Boss"] = 10}
local SEEDS = 2
local FIGHT_STEPS = 25 * 60
local SHORTEST_PRESS, SHORTEST_PAUSE = 0.07, 0.1

---@alias Pilot fun(game: Game): boolean whether the button is down in the next step

---@class Fight
---@field steps integer how long the ship lasted, or the whole fight
---@field score integer
---@field charged_shots integer
---@field presses number[] how many seconds each one lasted
---@field pauses number[] how many seconds passed between two presses

---@return Pilot
local function new_bot()
   local bot = Bot.new()
   return function(game) return Bot.is_button_down(bot, game) end
end

---@return Pilot
local function new_idler()
   return function() return false end
end

---@param game Game
---@param counted table<table, boolean> the Charged Shots of earlier steps
---@return integer
local function count_new_charged_shots(game, counted)
   local count = 0
   for _, shot in ipairs(game.bullets) do
      if shot.kind == "charged" and shot.owner == "player" and not counted[shot] then
         counted[shot] = true
         count += 1
      end
   end
   return count
end

---@param wave integer
---@param seed integer
---@param pilot Pilot
---@return Fight
local function fight(wave, seed, pilot)
   math.randomseed(seed)
   local game = H.start_game("demo", wave)
   Audio.cut_to_title()
   local result = {steps = 0, charged_shots = 0, presses = {}, pauses = {}}
   local was_down, changed_at, counted = false, nil, {}
   repeat
      local down = pilot(game)
      if down ~= was_down then
         local ended = down and result.pauses or result.presses
         if changed_at then ended[#ended + 1] = (result.steps - changed_at) * Clock.STEP end
         was_down, changed_at = down, result.steps
      end
      Game.step(game, {down}, Clock.STEP)
      result.steps += 1
      result.charged_shots += count_new_charged_shots(game, counted)
   until result.steps == FIGHT_STEPS or game.state == "ship_destroyed" or game.state == "transition"
   result.score = game.score
   return result
end

---@param wave integer
---@param new_pilot fun(): Pilot
---@return Fight[]
local function fights(wave, new_pilot)
   local results = {}
   for seed = 1, SEEDS do results[seed] = fight(wave, seed, new_pilot()) end
   return results
end

---@type table<integer, Fight[]> by Wave
local bot_fights = {}

---@param wave integer
---@return Fight[] results of the bot, the same for every test
local function bot_fights_in(wave)
   bot_fights[wave] = bot_fights[wave] or fights(wave, new_bot)
   return bot_fights[wave]
end

---@param results Fight[]
---@param field "steps"|"charged_shots"
---@return integer
local function total(results, field)
   local sum = 0
   for _, result in ipairs(results) do
      sum += result[field]
   end
   return sum
end

---@param value any
---@return any copy what a live reload would keep of it
local function copy_plain_data(value)
   local kind = type(value)
   assert(kind ~= "function" and kind ~= "userdata" and kind ~= "thread", "not plain data: "..kind)
   if kind ~= "table" then return value end
   assert(not getmetatable(value), "not plain data: a metatable")
   local copy = {}
   for key, item in pairs(value) do copy[key] = copy_plain_data(item) end
   return copy
end

---@param step integer when it is reloaded
---@return Pilot
local function new_reloaded_bot(step)
   local module, bot, steps = Bot, Bot.new(), 0
   return function(game)
      steps += 1
      if steps == step then
         package.loaded["src.bot"] = nil
         module, bot = require("src.bot"), copy_plain_data(bot)
         package.loaded["src.bot"] = Bot
      end
      return module.is_button_down(bot, game)
   end
end

return {
   ["it hits Enemies, fires Charged Shots and outlives a ship whose button is never pressed"] = function()
      for name, wave in pairs(WAVES) do
         local played, idle = bot_fights_in(wave), fights(wave, new_idler)
         for seed, result in ipairs(played) do
            assert(result.score > 0, "nothing hit in "..name..", seed "..seed)
         end
         assert(total(played, "charged_shots") > 0, "no Charged Shot in "..name)
         assert(total(played, "steps") > total(idle, "steps"), "no longer alive than an idle ship in "..name)
      end
   end,

   ["its presses are no shorter and no closer together than a person's"] = function()
      for name, wave in pairs(WAVES) do
         for _, result in ipairs(bot_fights_in(wave)) do
            assert(#result.presses > 5, "too few presses to tell in "..name)
            for _, seconds in ipairs(result.presses) do assert(seconds >= SHORTEST_PRESS, "a press of "..seconds) end
            for _, seconds in ipairs(result.pauses) do assert(seconds >= SHORTEST_PAUSE, "a pause of "..seconds) end
         end
      end
   end,

   ["a live reload in the middle of a fight changes nothing"] = function()
      local undisturbed, reloaded = bot_fights_in(5)[1], fight(5, 1, new_reloaded_bot(600))
      H.equal(reloaded.score, undisturbed.score, "score")
      H.equal(reloaded.steps, undisturbed.steps, "steps")
      H.equal(table.concat(reloaded.pauses, " "), table.concat(undisturbed.pauses, " "), "pauses")
   end,
}
