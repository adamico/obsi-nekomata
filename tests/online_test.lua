local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local Network = require("tests.scripted_network")
local Online = require("src.online")
local Title = require("src.scenes.title")
local equal = H.equal

local TEN_BEST = "list\nentry\t1\tNEK\t48000\nentry\t2\tOMA\t44250\nentry\t3\tTAK\t40500\nentry\t4\tCAT\t36750"
   .."\nentry\t5\tZAP\t33000\nentry\t6\tACE\t29250\nentry\t7\tBOB\t25500\nentry\t8\tKIT\t21750"
   .."\nentry\t9\tSUN\t18000\nentry\t10\tFOX\t14250"

---@param seconds number
---@param key string? a key that goes down in the first step
local function step_title(seconds, key)
   State.input.pressed = key and {[key] = true} or {}
   for _ = 1, math.max(math.floor(seconds * 60 + 0.5), 1) do
      Online.update(State.online, 1 / 60)
      Title.update(1 / 60)
      State.input.pressed = {}
   end
end

local function open_high_scores()
   H.new_game()
   State.records.scores = {500, 400, 300, 200, 100}
   Title.enter()
   step_title(0, "down")
end

---@return string texts that the title screen draws, one a line
local function title_texts()
   local texts = {}
   for _, call in ipairs(H.record_draws(Title.draw)) do texts[#texts + 1] = call.text end
   return table.concat(texts, "\n")
end

---@param text string
local function assert_shown(text)
   assert(title_texts():find(text, 1, true), text.." isn't shown in:\n"..title_texts())
end

---@param what string when it is checked
local function assert_only_local_scores(what)
   assert_shown("1. 500")
   assert(not title_texts():find("Online"), "the online list is shown "..what)
end

---@param connection ScriptedConnection
---@param text string
local function answer(connection, text)
   connection:accept()
   step_title(0)
   connection:answer(text)
   step_title(0)
   connection:finish(true)
   step_title(0)
end

---@param seed integer
---@param disturb fun(step: integer)
---@return string the whole run after ten seconds of Taps
local function play_run(seed, disturb)
   math.randomseed(seed)
   State.selected_wave = 1
   GamePlay.enter()
   for i = 1, 600 do
      disturb(i)
      Online.update(State.online, 1 / 60)
      H.step(1, i % 40 < 3)
   end
   return neko.dump(State.game)
end

return {
   ["the high scores show the online top 10 beside the local scores"] = function()
      Network.with(function(connections)
         open_high_scores()
         equal(connections[1].url, Config.ONLINE.server.."/com.kc00l.obsi", "address")
         connections[1]:accept()
         step_title(0)
         equal(#connections[1].sent, 1, "requests")
         equal((connections[1].sent[1]:gsub("%s", "")), '{"rules":2,"type":"list"}', "request")
         connections[1]:answer(TEN_BEST)
         step_title(0)
         assert_shown("1. NEK 48000")
         assert_shown("5. ZAP 33000")
         assert_shown("10. FOX 14250")
         assert_shown("1. 500")
         assert_shown("5. 100")
         equal(connections[1].status, "closing", "connection after the answer")
      end)
   end,

   ["the server isn't asked before the high scores are opened, nor during a run"] = function()
      Network.with(function(connections)
         H.new_game()
         Title.enter()
         step_title(1)
         play_run(1, function() end)
         equal(#connections, 0, "connections")
      end)
   end,

   ["without a server the high scores show the local ones, and the game waits before it tries again"] = function()
      Network.with(function(connections)
         open_high_scores()
         assert_only_local_scores("while connecting")
         connections[1]:fail()
         step_title(29)
         equal(#connections, 1, "connections in the first 29 seconds")
         assert_only_local_scores("after a failure")
         step_title(2)
         equal(#connections, 2, "connections after 31 seconds")
      end)
   end,

   ["opening the high scores again and again doesn't ask again and again"] = function()
      Network.with(function(connections)
         open_high_scores()
         connections[1]:fail()
         for _ = 1, 50 do
            step_title(0, "up")
            step_title(0, "down")
         end
         equal(#connections, 1, "connections")
      end)
   end,

   ["a server that never answers is given up"] = function()
      Network.with(function(connections)
         open_high_scores()
         step_title(16)
         equal(connections[1].status, "closed", "one that never accepts")
         step_title(30)
         connections[2]:accept()
         step_title(16)
         equal(connections[2].status, "closing", "one that accepts and says nothing")
         connections[2]:finish(false)
         step_title(1)
         assert_only_local_scores("after no answer")
      end)
   end,

   ["a list stays when the next request is refused, unreadable or cut off"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer(connections[1], TEN_BEST)
         for i, text in ipairs({"refused\trules", "", "\n\n", "hello\tthere\nentry\t1\tBAD\t1"}) do
            step_title(31)
            answer(connections[i + 1], text)
            assert_shown("1. NEK 48000")
         end
         step_title(31)
         connections[6]:accept()
         step_title(0)
         connections[6]:fail()
         step_title(1)
         assert_shown("1. NEK 48000")
      end)
   end,

   ["lines and fields that the game doesn't know are skipped, and so are bad entries"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer(connections[1], "list\tnew\nyou\t40\t120\nentry\t1\tNEK\t900\tnew\nentry\t2\nentry\tx\tBAD\t5"
            .."\nentry\t2\tbad\t5\nentry\t2\tBAD\t1.5\nentry\t2\tOMA\t800\n")
         assert_shown("1. NEK 900\n2. OMA 800\n3. ---")
      end)
   end,

   ["an online list without scores has ten empty places"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer(connections[1], "list")
         assert_shown("Online top 10")
         assert_shown("10. ---")
      end)
   end,

   ["losing the connection in the middle of a run changes nothing in the run"] = function()
      Network.with(function(connections)
         H.new_game()
         local undisturbed = play_run(7, function() end)
         open_high_scores()
         connections[1]:accept()
         step_title(0)
         local disturbed = play_run(7, function(step)
            if step == 300 then connections[1]:fail() end
         end)
         equal(disturbed, undisturbed, "the run")
         equal(State.online.state, "idle", "the link")
         equal(#connections, 1, "connections")
      end)
   end,

   ["an answer still arrives after a live reload"] = function()
      Network.with(function(connections)
         open_high_scores()
         connections[1]:accept()
         step_title(0)
         package.loaded["src.online"] = nil
         local reloaded = require("src.online")
         package.loaded["src.online"] = Online
         connections[1]:answer(TEN_BEST)
         reloaded.update(State.online, 1 / 60)
         assert_shown("1. NEK 48000")
      end)
   end,
}
