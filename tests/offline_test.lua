local Config = require("src.config")
local GameOver = require("src.scenes.game_over")
local GamePlay = require("src.scenes.game_play")
local H = require("tests.helper")
local Identity = require("src.identity")
local Leaderboard = require("src.leaderboard")
local Network = require("tests.scripted_network")
local Online = require("src.online")
local Save = require("src.save")
local Title = require("src.scenes.title")
local equal, step, answer = H.equal, Network.step, Network.answer

local LISTED = "list\nentry\t1\tNEK\t48000\nentry\t2\tOMA\t44250"
local PLAYER = {posting = true, letters = "NEK", id = ("0123456789abcdef"):rep(2)}
local DATE = os.time({year = 2026, month = 12, day = 27, hour = 12})

---Closes the game and starts it again with what it saved.
local function restart()
   H.new_game()
   State.records = Leaderboard.load(Save.read())
   State.online = Online.load(Save.read())
   State.identity = Identity.load(Save.read())
end

---@param saved table what the save holds when the game starts
local function start_with(saved)
   neko.save(saved)
   restart()
end

local function open_high_scores()
   Title.enter()
   step(Title, 0, {down = true})
end

---@param text string
---@param expected boolean
---@param what string
local function assert_shown(text, expected, what)
   local texts = H.texts(Title)
   equal(texts:find(text, 1, true) ~= nil, expected, what..", "..text.." in:\n"..texts.."\nshown")
end

---Runs `run` on another day.
---@param time integer
---@param run fun()
local function at(time, run)
   H.with_patched(os, {time = function() return time end}, run)
end

---@param score integer
local function end_run(score)
   GamePlay.enter()
   local game = State.game
   game.score, game.start_wave, game.wave, game.seconds = score, 4, 6, 95.7
   GameOver.enter()
   step(GameOver, 0)
end

---@param connections ScriptedConnection[]
---@return string scores that the game posted, oldest first
local function posted_scores(connections)
   local scores = {}
   for _, connection in ipairs(connections) do
      for _, message in ipairs(connection.sent) do
         if message:find('"post"', 1, true) then scores[#scores + 1] = message:match('"score": *(%d+)') end
      end
   end
   return table.concat(scores, " ")
end

---@param scores integer[] of runs that end without a network
---@param connections ScriptedConnection[]
local function play_offline(scores, connections)
   for _, score in ipairs(scores) do
      end_run(score)
      connections[#connections]:fail()
      step(GameOver, 0)
   end
end

return {
   ["the last list survives closing the game, and shows its date until a new one arrives"] = function()
      Network.with(function(connections)
         start_with({identity = PLAYER})
         at(DATE, function()
            open_high_scores()
            answer(connections[1], Title, LISTED.."\nown\t37\t1200")
            assert_shown("as of", false, "a fresh list")
            restart()
            open_high_scores()
            assert_shown("Online top 10, as of 27 Dec\n", true, "after a restart")
            assert_shown("1. NEK 48000\n2. OMA 44250\n3. ---", true, "after a restart")
            assert_shown("Your rank: 37   Best: 1200", true, "after a restart")
            answer(connections[2], Title, LISTED)
            assert_shown("as of", false, "a new list")
         end)
      end)
   end,

   ["a list shows its date once the game can't renew it"] = function()
      for name, fail in pairs({
         refused = function(connection) answer(connection, Title, "refused\trules") end,
         ["cut off"] = function(connection)
            connection:accept()
            step(Title, 0)
         end,
         unreachable = function() end,
      }) do
         Network.with(function(connections)
            start_with({})
            at(DATE, function()
               open_high_scores()
               answer(connections[1], Title, LISTED)
               connections[1]:finish(true)
               step(Title, 31)
               assert_shown("as of", false, "while asking again")
               fail(connections[2])
               connections[2]:fail()
               step(Title, 0)
               assert_shown("Online top 10, as of 27 Dec\n", true, name)
            end)
         end)
      end
   end,

   ["a list from another year shows the year"] = function()
      Network.with(function(connections)
         start_with({})
         at(DATE, function()
            open_high_scores()
            answer(connections[1], Title, LISTED)
         end)
         at(DATE + 10 * 86400, function()
            restart()
            open_high_scores()
            assert_shown("Online top 10, as of 27 Dec 2026\n", true, "in January")
         end)
      end)
   end,

   ["a player who has never been online sees only the local list"] = function()
      Network.with(function(connections)
         start_with({version = Config.RULES_VERSION, scores = {500}, max_wave = 2})
         open_high_scores()
         connections[1]:fail()
         step(Title, 1)
         assert_shown("Online", false, "never online")
         assert_shown("1. 500", true, "never online")
      end)
   end,

   ["a list made under other rules isn't shown"] = function()
      Network.with(function()
         start_with({online_list = {
            rules = Config.RULES_VERSION - 1, date = DATE, entries = {{rank = 1, letters = "NEK", score = 48000}},
         }})
         open_high_scores()
         assert_shown("Online", false, "an old list")
      end)
   end,

   ["a damaged list in the save doesn't stop the game, and its good entries stay"] = function()
      local rules, good = Config.RULES_VERSION, {rank = 1, letters = "NEK", score = 48000}
      Network.with(function()
         for i, damaged in ipairs({
            "text", 5, true, {1, 2}, {rules = rules}, {rules = rules, date = DATE},
            {rules = rules, date = DATE, entries = "text"}, {rules = rules, entries = {good}},
            {rules = rules, date = "today", entries = {good}}, {rules = rules, date = -5, entries = {good}},
            {rules = rules, date = 1.5, entries = {good}}, {rules = rules, date = math.maxinteger, entries = {good}},
            {rules = rules, date = 1e300, entries = {good}}, {date = DATE, entries = {good}},
         }) do
            start_with({online_list = damaged, max_wave = 3})
            open_high_scores()
            assert_shown("Online", false, "damaged list "..i)
            equal(State.records.max_wave, 3, "waves of save "..i)
         end
         local entries = {
            "text", 5, {}, {rank = "1", letters = "BAD", score = 1}, {rank = 1, letters = 5, score = 1},
            {rank = 1, letters = "bad", score = 1}, {rank = 1.5, letters = "BAD", score = 1},
            {rank = 1, letters = "BAD", score = {}}, {rank = 0, letters = "BAD", score = 1}, good,
         }
         for _, own in ipairs({"text", 5, {}, {rank = "first", score = 5}, {rank = 12, score = 1.5}}) do
            start_with({online_list = {rules = rules, date = DATE, entries = entries, own = own}})
            open_high_scores()
            assert_shown("1. NEK 48000\n2. ---", true, "damaged entries")
            assert_shown("Your rank", false, "damaged place")
         end
         for i = 1, 30 do entries[i] = good end
         start_with({online_list = {rules = rules, date = DATE, entries = entries}})
         open_high_scores()
         equal(select(2, H.texts(Title):gsub("NEK", "")), 10, "entries of a list that is too long")
      end)
   end,

   ["of several unsent scores only the best goes out, once, at the first look at the high scores"] = function()
      Network.with(function(connections)
         start_with({identity = PLAYER})
         play_offline({700, 1200, 900}, connections)
         restart()
         open_high_scores()
         equal(#connections, 4, "connections")
         answer(connections[4], Title, LISTED.."\nown\t37\t1200")
         equal(posted_scores(connections), "1200", "posts")
         local sent = connections[4].sent[1]:gsub("%s", "")
         for _, field in ipairs({
            '"letters":"NEK"', '"player":"'..PLAYER.id..'"', '"start_wave":4', '"wave":6', '"seconds":95', '"rules":2',
         }) do
            assert(sent:find(field, 1, true), field.." isn't in "..sent)
         end
         connections[4]:finish(true)
         step(Title, 31)
         answer(connections[5], Title, LISTED)
         restart()
         open_high_scores()
         answer(connections[6], Title, LISTED)
         equal(posted_scores(connections), "1200", "posts later")
      end)
   end,

   ["an unsent score stays until the server answers"] = function()
      for name, case in pairs({
         ["never accepted"] = {play = function() step(GameOver, 16) end, kept = true},
         ["cut off before the answer"] = {
            play = function(connection)
               connection:accept()
               step(GameOver, 0)
               connection:fail()
               step(GameOver, 0)
            end,
            kept = true,
         },
         ["never answered"] = {
            play = function(connection)
               connection:accept()
               step(GameOver, 16)
               connection:finish(true)
               step(GameOver, 0)
            end,
            kept = true,
         },
         ["game closed before the answer"] = {
            play = function(connection)
               connection:accept()
               step(GameOver, 0)
            end,
            kept = true,
         },
         ["refused for sending too often"] = {
            play = function(connection)
               answer(connection, Title, "refused\ttoo-often")
               connection:finish(true)
               step(GameOver, 120)
            end,
            kept = true,
         },
         ["answered with something else"] = {
            play = function(connection)
               answer(connection, GameOver, "<html>502")
               equal(connection.status, "closing", "connection")
               equal(#connection.sent, 1, "requests")
               connection:finish(true)
               step(GameOver, 0)
            end,
            kept = true,
         },
         ["refused without a reason"] = {
            play = function(connection)
               answer(connection, GameOver, "refused\t")
               connection:finish(true)
               step(GameOver, 0)
            end,
            kept = true,
         },
         ["closed by a server that slept"] = {
            play = function(connection)
               connection:accept()
               step(GameOver, 0)
               connection:finish(true)
               step(GameOver, 60)
            end,
            kept = true,
         },
         ["refused for a block"] = {
            play = function(connection) answer(connection, Title, "refused\tblocked") end, kept = false,
         },
         listed = {play = function(connection) answer(connection, Title, LISTED.."\nown\t37\t900") end, kept = false},
         refused = {play = function(connection) answer(connection, Title, "refused\tscore") end, kept = false},
      }) do
         Network.with(function(connections)
            start_with({identity = PLAYER})
            end_run(900)
            case.play(connections[1])
            local before = posted_scores(connections)
            restart()
            open_high_scores()
            answer(connections[2], Title, LISTED)
            equal(posted_scores(connections), (before..(case.kept and " 900" or "")):gsub("^ ", ""), name)
         end)
      end
   end,

   ["a score refused for its letters stays until the player signs with others"] = function()
      Network.with(function(connections)
         start_with({identity = PLAYER})
         end_run(900)
         answer(connections[1], Title, "refused\tletters")
         connections[1]:finish(true)
         restart()
         open_high_scores()
         answer(connections[2], Title, LISTED)
         connections[2]:finish(true)
         step(Title, 31)
         answer(connections[3], Title, LISTED)
         connections[3]:finish(true)
         step(Title, 0)
         equal(posted_scores(connections), "900", "posts with the refused letters")
         assert_shown("NEK is refused", true, "refused letters")
         Network.press(Title, "button", "button", "up", "button", "button", "button", "button")
         assert_shown("Posting: OEK", true, "other letters")
         answer(connections[4], Title, LISTED.."\nown\t37\t900")
         equal(posted_scores(connections), "900 900", "posts in the end")
         assert(connections[4].sent[1]:find('"OEK"', 1, true), connections[4].sent[1])
         equal(Online.load(Save.read()).unsent, nil, "unsent score in the end")
      end)
   end,

   ["a server that always says too often is asked once in each pause"] = function()
      Network.with(function(connections)
         start_with({identity = {posting = true, letters = "NEK", id = PLAYER.id, waiting = "letters"}})
         end_run(900)
         open_high_scores()
         for i = 1, 4 do
            answer(connections[i], Title, "refused\ttoo-often")
            equal(#connections[i].sent, 1, "requests of connection "..i)
            connections[i]:finish(true)
            step(Title, 29)
            equal(#connections, i, "connections before the pause ends")
            step(Title, 2)
         end
         answer(connections[5], Title, LISTED.."\nown\t37\t900")
         equal(posted_scores({connections[5]}), "900", "the score")
         assert(connections[5].sent[2]:find('"letters"', 1, true), "the change of letters")
         connections[5]:answer(LISTED.."\nown\t37\t900")
         step(Title, 0)
         equal(Identity.load(Save.read()).waiting, nil, "waiting change")
         equal(Online.load(Save.read()).unsent, nil, "unsent score")
      end)
   end,

   ["an unsent score goes out from the open high scores once the server is back"] = function()
      Network.with(function(connections)
         start_with({identity = PLAYER})
         play_offline({900}, connections)
         open_high_scores()
         step(Title, 31)
         connections[2]:fail()
         step(Title, 31)
         answer(connections[3], Title, LISTED.."\nown\t3\t900")
         equal(posted_scores(connections), "900", "posts")
         connections[3]:answer(LISTED.."\nown\t3\t900")
         step(Title, 0)
         assert_shown("as of", false, "a fresh list")
      end)
   end,

   ["the first post after a restart sends the best of the new run and the unsent one"] = function()
      for score, expected in pairs({[500] = "1200", [1500] = "1500"}) do
         Network.with(function(connections)
            start_with({identity = PLAYER})
            play_offline({1200}, connections)
            restart()
            end_run(score)
            answer(connections[2], Title, LISTED.."\nown\t37\t"..expected)
            equal(posted_scores(connections), expected, "posts after a run of "..score)
            connections[2]:finish(true)
            step(GameOver, 0)
            restart()
            open_high_scores()
            answer(connections[3], Title, LISTED)
            equal(posted_scores(connections), expected, "posts later")
         end)
      end
   end,

   ["a run that ends while another score is on its way loses neither"] = function()
      for score, expected in pairs({[500] = "900", [1500] = "900 1500"}) do
         Network.with(function(connections)
            start_with({identity = PLAYER})
            end_run(900)
            connections[1]:accept()
            step(GameOver, 0)
            end_run(score)
            connections[1]:answer(LISTED.."\nown\t37\t900")
            step(GameOver, 0)
            if score > 900 then
               restart()
               open_high_scores()
               equal(State.online.unsent.score, score, "unsent score after the first answer")
            end
            equal(posted_scores({connections[1]}), expected, "posts")
         end)
      end
   end,

   ["an unsent score isn't sent while posting is off, unanswered or without letters"] = function()
      for name, identity in pairs({
         off = {posting = false, letters = PLAYER.letters, id = PLAYER.id}, damaged = {posting = "yes"},
         ["without letters"] = {posting = true, id = PLAYER.id},
      }) do
         Network.with(function(connections)
            start_with({identity = PLAYER})
            play_offline({900}, connections)
            local saved = assert(neko.load())
            saved.identity = identity
            start_with(saved)
            open_high_scores()
            answer(connections[2], Title, LISTED)
            equal(posted_scores(connections), "", "posts when "..name)
         end)
      end
   end,

   ["an unsent score made under other rules isn't sent"] = function()
      Network.with(function(connections)
         start_with({identity = PLAYER})
         play_offline({900}, connections)
         local rules = Config.RULES_VERSION
         H.with_patched(Config, {RULES_VERSION = rules + 1}, function()
            restart()
            open_high_scores()
            answer(connections[2], Title, LISTED)
            connections[2]:finish(true)
            step(Title, 0)
            end_run(100)
            answer(connections[3], Title, LISTED)
         end)
         equal(posted_scores(connections), "100", "posts")
      end)
   end,

   ["a damaged unsent score doesn't stop the game and isn't sent"] = function()
      Network.with(function(connections)
         local rules = Config.RULES_VERSION
         for i, damaged in ipairs({
            "text", 5, true, {1, 2}, {}, {rules = rules}, {score = 900, start_wave = 1, wave = 2, seconds = 60},
            {rules = rules, score = "900", start_wave = 1, wave = 2, seconds = 60},
            {rules = rules, score = 0, start_wave = 1, wave = 2, seconds = 60},
            {rules = rules, score = 9.5, start_wave = 1, wave = 2, seconds = 60},
            {rules = rules, score = 1e300, start_wave = 1, wave = 2, seconds = 60},
            {rules = rules, score = 900, start_wave = {}, wave = 2, seconds = 60},
            {rules = rules, score = 900, start_wave = 1, seconds = 60},
            {rules = rules, score = 900, start_wave = 1, wave = 2, seconds = -1},
         }) do
            start_with({identity = PLAYER, unsent_run = damaged})
            open_high_scores()
            answer(connections[#connections], Title, LISTED)
            equal(posted_scores(connections), "", "posts for damaged run "..i)
         end
         end_run(50)
         equal(Online.load(Save.read()).unsent.score, 50, "the unsent score after the next run")
      end)
   end,

   ["a new run starts at once while a score waits for the network, and isn't disturbed"] = function()
      Network.with(function(connections)
         ---@param disturb fun(step: integer)
         ---@return string
         local function play(disturb)
            end_run(900)
            step(GameOver, 1)
            step(GameOver, 0, {button = true})
            equal(State.next_scene, "game_play", "scene after the button")
            State.next_scene = nil
            math.randomseed(7)
            GamePlay.enter()
            for i = 1, 600 do
               disturb(i)
               Online.update(State.online, 1 / 60)
               H.step(1, i % 40 < 3)
            end
            return neko.dump(State.game)
         end
         start_with({identity = {posting = false}})
         local undisturbed = play(function() end)
         for name, event in pairs({
            unreachable = function() end,
            fails = function(connection) connection:fail() end,
            answers = function(connection) connection:answer(LISTED.."\nown\t37\t900") end,
         }) do
            start_with({identity = PLAYER})
            local disturbed = play(function(i)
               local connection = connections[#connections]
               if name ~= "unreachable" and i == 100 then connection:accept() end
               if i == 300 then event(connection) end
            end)
            equal(disturbed, undisturbed, "the run when the server "..name)
         end
      end)
   end,
}
