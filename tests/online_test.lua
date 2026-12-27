local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local Network = require("tests.scripted_network")
local Online = require("src.online")
local Title = require("src.scenes.title")
local equal, step, answer_and_finish = H.equal, Network.step, Network.answer_and_finish

local TEN_BEST = "list\nentry\t1\tNEK\t48000\nentry\t2\tOMA\t44250\nentry\t3\tTAK\t40500\nentry\t4\tCAT\t36750"
   .."\nentry\t5\tZAP\t33000\nentry\t6\tACE\t29250\nentry\t7\tBOB\t25500\nentry\t8\tKIT\t21750"
   .."\nentry\t9\tSUN\t18000\nentry\t10\tFOX\t14250"

local function open_high_scores()
   H.new_game()
   State.records.scores = {500, 400, 300, 200, 100}
   Title.enter()
   step(Title, 0, {down = true})
end

---@param text string
local function assert_shown(text)
   assert(H.texts(Title):find(text, 1, true), text.." isn't shown in:\n"..H.texts(Title))
end

---@param what string when it is checked
local function assert_only_local_scores(what)
   assert_shown("1. 500")
   assert(not H.texts(Title):find("Online"), "the online list is shown "..what)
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
         step(Title, 0)
         equal(#connections[1].sent, 1, "requests")
         equal(connections[1]:last_request(), '{"rules":2,"type":"list"}', "request")
         connections[1]:answer(TEN_BEST)
         step(Title, 0)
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
         step(Title, 1)
         play_run(1, function() end)
         equal(#connections, 0, "connections")
      end)
   end,

   ["without a server the high scores show the local ones, and the game waits before it tries again"] = function()
      Network.with(function(connections)
         open_high_scores()
         assert_only_local_scores("while connecting")
         connections[1]:fail()
         step(Title, 29)
         equal(#connections, 1, "connections in the first 29 seconds")
         assert_only_local_scores("after a failure")
         step(Title, 2)
         equal(#connections, 2, "connections after 31 seconds")
      end)
   end,

   ["opening the high scores again and again doesn't ask again and again"] = function()
      Network.with(function(connections)
         open_high_scores()
         connections[1]:fail()
         for _ = 1, 50 do
            step(Title, 0, {up = true})
            step(Title, 0, {down = true})
         end
         equal(#connections, 1, "connections")
      end)
   end,

   ["a server that never answers is given up"] = function()
      Network.with(function(connections)
         open_high_scores()
         step(Title, 16)
         equal(connections[1].status, "closed", "one that never accepts")
         step(Title, 30)
         connections[2]:accept()
         step(Title, 16)
         equal(connections[2].status, "closing", "one that accepts and says nothing")
         connections[2]:finish(false)
         step(Title, 1)
         assert_only_local_scores("after no answer")
      end)
   end,

   ["a list stays when the next request is refused, unreadable or cut off"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_and_finish(connections[1], Title, TEN_BEST)
         for i, text in ipairs({"refused\trules", "", "\n\n", "hello\tthere\nentry\t1\tBAD\t1"}) do
            step(Title, 31)
            answer_and_finish(connections[i + 1], Title, text)
            assert_shown("1. NEK 48000")
         end
         step(Title, 31)
         connections[6]:accept()
         step(Title, 0)
         connections[6]:fail()
         step(Title, 1)
         assert_shown("1. NEK 48000")
      end)
   end,

   ["lines and fields that the game doesn't know are skipped, and so are bad entries"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_and_finish(connections[1], Title, "list\tnew\nyou\t40\t120\nentry\t1\tNEK\t900\tnew"
            .."\nentry\t2\nentry\tx\tBAD\t5\nentry\t2\tbad\t5\nentry\t2\tBAD\t1.5\nentry\t2\tOMA\t800\n")
         assert_shown("1. NEK 900\n2. OMA 800\n3. ---")
      end)
   end,

   ["an online list without scores has ten empty places"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_and_finish(connections[1], Title, "list")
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
         step(Title, 0)
         local disturbed = play_run(7, function(step)
            if step == 300 then connections[1]:fail() end
         end)
         equal(disturbed, undisturbed, "the run")
         equal(State.online.state, "idle", "the link")
         equal(#connections, 1, "connections")
      end)
   end,

   ["a list that can't be saved doesn't stop the run"] = function()
      Network.with(function(connections)
         open_high_scores()
         connections[1]:accept()
         step(Title, 0)
         connections[1]:answer(TEN_BEST)
         H.with_patched(neko, {save = function() error("neko.save: write: No space left on device", 0) end}, function()
            play_run(7, function() end)
         end)
         equal(#State.online.list.entries, 10, "entries")
      end)
   end,

   ["an answer still arrives after a live reload"] = function()
      Network.with(function(connections)
         open_high_scores()
         connections[1]:accept()
         step(Title, 0)
         package.loaded["src.online"] = nil
         local reloaded = require("src.online")
         package.loaded["src.online"] = Online
         connections[1]:answer(TEN_BEST)
         reloaded.update(State.online, 1 / 60)
         assert_shown("1. NEK 48000")
      end)
   end,
}
