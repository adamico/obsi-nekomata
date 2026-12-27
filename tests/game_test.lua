local Bullet = require("src.bullet")
local Game = require("src.game")
local H = require("tests.helper")
local equal = H.equal

---@type GameKind[]
local NOT_RUNS = {"tutorial", "demo"}

---@param value any
---@return string text the same for equal data
local function describe(value)
   if type(value) ~= "table" then return tostring(value) end
   local parts = {}
   for key, field in pairs(value) do parts[#parts + 1] = tostring(key).."="..describe(field) end
   table.sort(parts)
   return "{"..table.concat(parts, " ").."}"
end

---@return string text the records, the Unsent Score, what is still to be sent or saved, and the save
local function what_lasts()
   return describe({State.records, State.online, State.identity, State.save, State.selected_wave, neko.load()})
end

---@param kind GameKind
---@param wave integer
---@return Game
local function start_fight(kind, wave)
   local game = H.start_game(kind, wave)
   H.fly_until(function() return game.player.state == "moving" end)
   return game
end

---Starts a fight in Wave 5 for a player who posts, with a score that waits for the server.
---@param kind GameKind
---@return Game
local function start_with_records(kind)
   local game = start_fight(kind, 5)
   State.records = {scores = {500, 400, 300, 200, 100}, max_wave = 5}
   State.identity = {posting = true, letters = "NEK", id = ("0123456789abcdef"):rep(2)}
   State.online.unsent = {score = 450, start_wave = 1, wave = 3, seconds = 60}
   neko.save({version = 1, scores = {500, 400, 300, 200, 100}, max_wave = 5})
   return game
end

---@param game Game
local function clear_wave(game)
   for _, e in ipairs(game.enemies) do e.dead = true end
   game.spawn_queue = {}
   H.fly(1)
end

---@param game Game
---@return string best the text under "Best" in the side panel
local function shown_best(game)
   local calls = H.record_draws(function() Game.draw_panels(game) end)
   for i, call in ipairs(calls) do
      if call.text == "Best" then return calls[i + 1].text end
   end
   error("no best score")
end

return {
   ["the ship follows the samples it is given, not the player's button"] = function()
      for _, kind in ipairs({"run", "tutorial", "demo"}) do
         local game = start_fight(kind, 5)
         H.fly(60)
         equal(H.count_shots(game, "player"), 0, kind.."'s shots without a press")
         local dir = game.player.dir
         H.fly(1, true)
         H.fly(1)
         equal(H.count_shots(game, "player"), 1, kind.."'s shots after a Tap")
         equal(game.player.dir, -dir, kind.."'s direction after a Tap")
      end
   end,

   ["a game that isn't a Run changes no records, Unsent Score or save, even with a new best score"] = function()
      for _, kind in ipairs(NOT_RUNS) do
         local game = start_with_records(kind)
         local before = what_lasts()
         game.score = 99999
         clear_wave(game)
         equal(game.state, "transition", kind.."'s state")
         equal(what_lasts(), before, kind.." after a cleared Wave")
         H.fly_until(function() return game.player.state == "moving" end)
         game.player.health = 1
         Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
         H.fly_until(function() return game.over end)
         H.fly(10)
         equal(what_lasts(), before, kind.." after the ship's destruction")
         equal(game.rank, nil, kind.."'s rank")
         equal(State.next_scene, nil, kind.."'s next scene")
      end
   end,

   ["only a Run shows a higher current score as the best one"] = function()
      for kind, best in pairs({run = "900", tutorial = "500", demo = "500"}) do
         local game = start_with_records(kind)
         game.score = 40
         equal(shown_best(game), "500", kind.."'s best score below the record")
         game.score = 900
         equal(shown_best(game), best, kind.."'s best score above the record")
      end
   end,

   ["the field can be drawn without the side panels"] = function()
      local game = start_fight("tutorial", 5)
      local calls = H.record_draws(function() Game.draw_field(game) end)
      equal(#H.matching(calls, {sprite = "ship"}), 1, "ships")
      for _, call in ipairs(calls) do equal(call.text, nil, "text") end
      calls = H.record_draws(function() Game.draw_panels(game) end)
      equal(#H.matching(calls, {sprite = "ship"}), 0, "ships in the panels")
      equal(#H.matching(calls, {text = "Score"}), 1, "score in the panels")
   end,
}
