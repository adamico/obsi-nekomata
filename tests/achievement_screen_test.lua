local Achievements = require("src.achievements")
local Config = require("src.config")
local Game = require("tests.whole_game")
local GameOver = require("src.scenes.game_over")
local H = require("tests.helper")
local Network = require("tests.scripted_network")
local equal, press = H.equal, Game.press

local LINE = {x = 160, y = 107}

---@param run fun()
---@param achievements table? as they are saved
local function with_game(run, achievements)
   Network.with(function()
      Game.start({version = Config.RULES_VERSION, max_wave = 1, achievements = achievements})
      run()
   end)
end

local function open_list()
   press({down = true})
   press({down = true})
   press({button = true})
   equal(State.scene, "achievements", "scene")
end

---@param names string[] of the achievements that the last Run unlocked
---@return string
local function texts_after(names)
   H.new_game()
   State.game.unlocked = names
   GameOver.enter()
   return H.texts(GameOver)
end

return {
   ["the third line of the title opens the list, and any key or tap leaves it"] = function()
      for _, key in ipairs({"button", "up", "down", "left", "right"}) do
         with_game(function()
            open_list()
            press({[key] = true})
            equal(State.scene, "title", "scene after "..key)
         end)
      end
   end,

   ["a tap on the third line opens the list, and the next tap leaves it"] = function()
      with_game(function()
         press({button = true, tap = LINE})
         equal(State.scene, "achievements", "scene after a tap")
         press({button = true, tap = {x = 10, y = 10}})
         equal(State.scene, "title", "scene after another tap")
      end)
   end,

   ["the title says how many are unlocked"] = function()
      with_game(function()
         press({down = true})
         press({down = true})
         assert(Game.shows("> Achievements <"), "the line isn't selected")
         assert(Game.shows("2 of 10 unlocked"), "no count")
      end, {unlocked = {combo = true, near_misses = true}})
   end,

   ["the list shows each name and rule, with the count of Pest Control"] = function()
      with_game(function()
         open_list()
         for _, entry in ipairs(Config.ACHIEVEMENTS) do
            equal(Game.shows(entry.name), not entry.secret, entry.name)
            equal(Game.shows(entry.rule), not entry.secret, entry.rule)
         end
         assert(Game.shows("(412 / 1000)"), "no count")
      end, {counts = {enemies_destroyed = 412}})
   end,

   ["a secret achievement shows as question marks until it is unlocked"] = function()
      with_game(function()
         open_list()
         equal(#H.matching(H.record_draws(Game.draw), {text = "???"}), 2, "question marks of the other one")
         assert(Game.shows("Warning Shots"), "the unlocked one is still secret")
      end, {unlocked = {misses_in_a_row = true}})
   end,

   ["an unlocked achievement has a bright medal, the others a dark one"] = function()
      with_game(function()
         open_list()
         local medals = H.matching(H.record_draws(Game.draw), {sprite = "medal"})
         equal(#medals, #Config.ACHIEVEMENTS, "medals")
         equal(#H.matching(medals, {image = "silhouette"}), #Config.ACHIEVEMENTS - 1, "dark medals")
      end, {unlocked = {combo = true}})
   end,

   ["the game over screen names the achievement of the Run, or counts them"] = function()
      equal(texts_after({}):find("unlocked", 1, true), nil, "a text without any")
      assert(texts_after({"On a Roll"}):find("Achievement unlocked: On a Roll", 1, true), "no name")
      assert(texts_after({"On a Roll", "Small Arms"}):find("2 achievements unlocked", 1, true), "no count")
   end,

   ["what the game over screen names isn't announced in the next Run"] = function()
      local game = H.new_game()
      Achievements.unlock(game, "combo")
      GameOver.enter()
      game = H.new_game()
      H.step(1)
      equal(game.notice, nil, "notice")
   end,
}
