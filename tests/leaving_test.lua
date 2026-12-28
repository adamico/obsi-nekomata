local GameOver = require("src.scenes.game_over")
local H = require("tests.helper")
local Identity = require("src.identity")
local Network = require("tests.scripted_network")
local Online = require("src.online")
local Save = require("src.save")
local Title = require("src.scenes.title")
local equal, step = H.equal, Network.step

local ID = ("0123456789abcdef"):rep(2)
local OTHERS = "list\nentry\t1\tOMA\t44250"
local REMOVED = OTHERS.."\nremoved"
local WITH_OWN = OTHERS.."\nentry\t2\tNEK\t1200\nown\t2\t1200"

---@param ... string names in State.input.pressed, each in a step of its own
local function press(...)
   Network.press(Title, ...)
end

---@param text string
local function assert_shown(text)
   assert(H.find_text(Title, text), text.." isn't shown")
end

---Starts the game with what the save holds.
local function restart()
   local saved = assert(neko.load())
   H.new_game()
   neko.save(saved)
   State.online = Online.load(Save.read())
   State.identity = Identity.load(Save.read())
   Title.enter()
end

---@param identity table? as in the save. By default a player who posts as NEK
local function start(identity)
   neko.save({identity = identity or {posting = true, letters = "NEK", id = ID}})
   restart()
end

---@param identity table?
local function open_high_scores(identity)
   start(identity)
   press("down")
end

local function change_letters()
   press("button", "button", "up", "button", "button", "button", "button")
end

local function stop_posting()
   press("button", "right", "button", "left", "button")
end

local function start_posting()
   press("button", "left", "button")
end

---@param score integer
local function end_run(score)
   State.game.score = score
   GameOver.enter()
end

---@param connection ScriptedConnection
---@return string[] types of the requests sent, oldest first
local function types(connection)
   local list = {}
   for i, text in ipairs(connection.sent) do list[i] = text:match('"type":%s*"(%w+)"') end
   return list
end

---@param connection ScriptedConnection
---@param text string
local function reply(connection, text)
   connection:answer(text)
   step(Title, 0)
end

---@param connection ScriptedConnection
local function accept(connection)
   connection:accept()
   step(Title, 0)
end

---Answers the list that the high scores ask for when they open, and ends that connection.
---@param connection ScriptedConnection
local function answer_list(connection)
   Network.answer_and_finish(connection, Title, WITH_OWN)
end

return {
   ["only the answer to a removal ends it"] = function()
      for name, wrong in pairs({
         ["another list"] = OTHERS, ["something else"] = "<html>502", ["a refusal"] = "refused\trules",
      }) do
         Network.with(function(connections)
            open_high_scores()
            accept(connections[1])
            stop_posting()
            reply(connections[1], WITH_OWN)
            equal(table.concat(types(connections[1]), " "), "list remove", "requests")
            reply(connections[1], wrong)
            equal(connections[1].status, "closing", "connection after "..name)
            equal(Identity.load(Save.read()).waiting, "remove", "waiting change after "..name)
            connections[1]:finish(true)
            step(Title, 31)
            accept(connections[2])
            equal(table.concat(types(connections[2]), " "), "remove", "requests of the next connection after "..name)
            reply(connections[2], REMOVED)
            equal(Identity.load(Save.read()).waiting, nil, "waiting change in the end after "..name)
         end)
      end
   end,

   ["a change waits when the server closes the connection without an answer, or answers something else"] = function()
      for name, fate in pairs({
         closed = function() end, ["something else"] = function(connection) reply(connection, "<html>502") end,
      }) do
         for _, waiting in ipairs({"letters", "remove"}) do
            Network.with(function(connections)
               start({posting = waiting == "letters", letters = "NEK", id = ID, waiting = waiting})
               step(Title, 0)
               accept(connections[1])
               fate(connections[1])
               connections[1]:finish(true)
               step(Title, 29)
               equal(#connections, 1, "connections before the pause ends")
               step(Title, 2)
               accept(connections[2])
               equal(table.concat(types(connections[2]), " "), waiting, "requests after "..name)
            end)
         end
      end
   end,

   ["other letters go out at once and show on the player's entry, without a new score"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         change_letters()
         equal(#connections, 2, "connections")
         accept(connections[2])
         equal(connections[2]:last_request():match('"letters":"(%u+)"'), "OEK", "letters")
         assert(connections[2]:last_request():find('"player":"'..ID..'"', 1, true), "no player")
         equal(table.concat(types(connections[2]), " "), "letters", "requests")
         reply(connections[2], (WITH_OWN:gsub("NEK", "OEK")))
         assert_shown("2. OEK 1200")
         equal(Identity.load(Save.read()).letters, "OEK", "saved letters")
         equal(connections[2].status, "closing", "connection")
      end)
   end,

   ["letters changed without a server go out the next time the game starts, and only once"] = function()
      Network.with(function(connections)
         open_high_scores()
         connections[1]:fail()
         change_letters()
         connections[2]:fail()
         step(Title, 29)
         equal(#connections, 2, "connections before the pause ends")
         restart()
         step(Title, 0)
         equal(#connections, 3, "connections after a restart")
         accept(connections[3])
         equal(connections[3]:last_request():match('"letters":"(%u+)"'), "OEK", "letters")
         reply(connections[3], WITH_OWN)
         connections[3]:finish(true)
         step(Title, 60)
         restart()
         step(Title, 0)
         equal(#connections, 3, "connections once the server has them")
      end)
   end,

   ["a change that got no answer is sent again after a pause while the title shows"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         change_letters()
         accept(connections[2])
         connections[2]:fail()
         press("up")
         step(Title, 31)
         accept(connections[3])
         equal(table.concat(types(connections[3]), " "), "letters", "requests")
      end)
   end,

   ["letters changed again before the answer go out too"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         change_letters()
         accept(connections[2])
         change_letters()
         reply(connections[2], WITH_OWN)
         equal(connections[2]:last_request():match('"letters":"(%u+)"'), "PEK", "letters")
         reply(connections[2], WITH_OWN)
         equal(Identity.load(Save.read()).waiting, nil, "waiting change")
      end)
   end,

   ["confirming the same letters sends nothing"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         press("button", "button", "button", "button", "button", "button")
         equal(#connections, 1, "connections")
         assert_shown("Posting: NEK")
      end)
   end,

   ["a score sent with the old letters doesn't bring them back"] = function()
      Network.with(function(connections)
         start()
         end_run(1200)
         Title.enter()
         press("down")
         accept(connections[1])
         change_letters()
         equal(connections[1]:last_request():match('"letters":"(%u+)"'), "NEK", "letters of the score")
         reply(connections[1], WITH_OWN)
         equal(table.concat(types(connections[1]), " "), "post letters", "requests")
         equal(connections[1]:last_request():match('"letters":"(%u+)"'), "OEK", "letters in the end")
      end)
   end,

   ["a player whose new letters are refused is told and can pick others"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         change_letters()
         accept(connections[2])
         reply(connections[2], "refused\tletters")
         connections[2]:finish(true)
         restart()
         press("down")
         assert_shown("OEK is refused")
         press("button")
         assert_shown("The server refuses OEK. Pick other letters.")
         press("button")
         assert_shown("Those letters are refused")
         press("button", "button", "button", "button")
         assert_shown("Those letters are refused")
         answer_list(connections[3])
         press("left", "up", "button", "button")
         assert_shown("Posting: OEL")
         accept(connections[4])
         equal(table.concat(types(connections[4]), " "), "letters", "requests")
         equal(connections[4]:last_request():match('"letters":"(%u+)"'), "OEL", "letters")
      end)
   end,

   ["letters refused with a score aren't sent again as a change"] = function()
      Network.with(function(connections)
         start({posting = true, letters = "KKK", id = ID, waiting = "letters"})
         end_run(300)
         accept(connections[1])
         reply(connections[1], "refused\tletters")
         equal(table.concat(types(connections[1]), " "), "post", "requests")
         equal(connections[1].status, "closing", "connection")
      end)
   end,

   ["refused letters are sent once, and the other requests go on"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         change_letters()
         accept(connections[2])
         reply(connections[2], "refused\tletters")
         equal(#connections[2].sent, 1, "requests")
         equal(connections[2].status, "closing", "connection")
         connections[2]:finish(true)
         step(Title, 31)
         accept(connections[3])
         equal(table.concat(types(connections[3]), " "), "list", "requests of the next connection")
      end)
   end,

   ["stopping removes the entry at once, and nothing about the player is sent afterwards"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         assert_shown("NEK 1200")
         stop_posting()
         assert_shown("Posting: off")
         accept(connections[2])
         equal(table.concat(types(connections[2]), " "), "remove", "requests")
         assert(connections[2]:last_request():find('"player":"'..ID..'"', 1, true), "no player")
         assert(not connections[2]:last_request():find("letters"), "letters in the removal")
         reply(connections[2], REMOVED)
         assert(not H.find_text(Title, "NEK 1200"), "the entry still shows")
         connections[2]:finish(true)
         step(Title, 31)
         accept(connections[3])
         equal(connections[3]:last_request(), '{"rules":2,"type":"list"}', "request for the list")
         connections[3]:finish(true)
         end_run(5000)
         step(GameOver, 60)
         restart()
         step(Title, 60)
         equal(#connections, 3, "connections after a run and a restart")
      end)
   end,

   ["a removal without a server goes out at the next start, and the player's rank is gone meanwhile"] = function()
      Network.with(function(connections)
         open_high_scores()
         accept(connections[1])
         reply(connections[1], OTHERS.."\nown\t37\t1200")
         connections[1]:finish(true)
         step(Title, 0)
         assert_shown("Your rank: 37")
         stop_posting()
         connections[2]:fail()
         step(Title, 1)
         assert(not H.find_text(Title, "Your rank"), "the rank still shows")
         restart()
         step(Title, 0)
         accept(connections[3])
         equal(table.concat(types(connections[3]), " "), "remove", "requests")
      end)
   end,

   ["stopping takes back a score that hasn't gone out"] = function()
      for name, prepare in pairs({
         connecting = function() end,
         asking = function(connection) accept(connection) end,
      }) do
         Network.with(function(connections)
            start()
            end_run(1200)
            Title.enter()
            press("down")
            prepare(connections[1])
            stop_posting()
            if name == "connecting" then accept(connections[1]) else reply(connections[1], WITH_OWN) end
            local sent = table.concat(types(connections[1]), " ")
            equal(sent, name == "connecting" and "remove" or "post remove", "requests while "..name)
            reply(connections[1], REMOVED)
            equal(#connections[1].sent, name == "connecting" and 1 or 2, "requests in the end while "..name)
            equal(connections[1].status, "closing", "connection while "..name)
         end)
      end
   end,

   ["stopping forgets the unsent score, and starting again posts nothing old"] = function()
      for name, lose in pairs({
         ["never sent"] = function(connection) connection:fail() end,
         queued = function() end,
         ["on its way"] = function(connection)
            accept(connection)
            equal(table.concat(types(connection), " "), "post", "requests")
         end,
      }) do
         Network.with(function(connections)
            start()
            end_run(1200)
            lose(connections[1])
            step(GameOver, 0)
            Title.enter()
            press("down")
            stop_posting()
            start_posting()
            for _ = 1, 2 do
               for _, connection in ipairs(connections) do
                  if connection.status ~= "closed" then connection:fail() end
               end
               step(Title, 31)
            end
            restart()
            press("down")
            local connection = connections[#connections]
            accept(connection)
            for _ = 1, 4 do reply(connection, REMOVED) end
            equal(table.concat(types(connection), " "), "remove", "requests in the end when "..name)
            equal(State.online.unsent, nil, "unsent score when "..name)
            for i = 2, #connections do
               assert(not table.concat(types(connections[i]), " "):find("post"), "an old score went out when "..name)
            end
         end)
      end
   end,

   ["a late answer to a score from before stopping doesn't count for the next score"] = function()
      for _, late in ipairs({WITH_OWN, "refused\tblocked"}) do
         Network.with(function(connections)
            start()
            end_run(1200)
            Title.enter()
            press("down")
            accept(connections[1])
            stop_posting()
            start_posting()
            end_run(300)
            reply(connections[1], late)
            reply(connections[1], REMOVED)
            equal(table.concat(types(connections[1]), " "), "post remove post", "requests")
            assert(connections[1]:last_request():find('"score":300', 1, true), connections[1]:last_request())
         end)
      end
   end,

   ["a blocked player's removal goes out like any other"] = function()
      Network.with(function(connections)
         start()
         end_run(1200)
         accept(connections[1])
         reply(connections[1], "refused\tblocked")
         connections[1]:finish(true)
         Title.enter()
         press("down")
         stop_posting()
         accept(connections[2])
         equal(table.concat(types(connections[2]), " "), "remove", "requests")
         reply(connections[2], REMOVED)
         equal(Identity.load(Save.read()).waiting, nil, "waiting change")
      end)
   end,

   ["stopping while a connection closes sends the removal over the next one"] = function()
      Network.with(function(connections)
         open_high_scores()
         accept(connections[1])
         reply(connections[1], WITH_OWN)
         equal(connections[1].status, "closing", "connection")
         stop_posting()
         connections[1]:finish(true)
         step(Title, 0)
         accept(connections[2])
         equal(table.concat(types(connections[2]), " "), "remove", "requests")
      end)
   end,

   ["posting again makes a new entry with the next score"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         stop_posting()
         accept(connections[2])
         reply(connections[2], REMOVED)
         connections[2]:finish(true)
         step(Title, 0)
         start_posting()
         assert_shown("Posting: NEK")
         step(Title, 1)
         equal(#connections, 2, "connections before the next score")
         end_run(300)
         step(GameOver, 0)
         accept(connections[3])
         equal(table.concat(types(connections[3]), " "), "post", "requests")
         assert(connections[3]:last_request():find('"score":300', 1, true), connections[3]:last_request())
      end)
   end,

   ["posting again before the removal went out sends the removal first, then the new score"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         stop_posting()
         connections[2]:fail()
         step(Title, 0)
         start_posting()
         change_letters()
         connections[3]:fail()
         step(Title, 0)
         restart()
         end_run(300)
         accept(connections[4])
         equal(table.concat(types(connections[4]), " "), "remove", "requests before the removal's answer")
         reply(connections[4], REMOVED)
         equal(table.concat(types(connections[4]), " "), "remove post", "requests")
         assert(connections[4]:last_request():find('"letters":"OEK"', 1, true), connections[4]:last_request())
         reply(connections[4], OTHERS.."\nown\t2\t300")
         equal(#connections[4].sent, 2, "requests in the end")
         equal(State.online.posted.rank, 2, "rank")
         restart()
         equal(State.identity.waiting, nil, "waiting change")
      end)
   end,

   ["a score isn't sent while the removal before it is refused, cut off or unanswered"] = function()
      for name, fate in pairs({
         refused = function(connection) reply(connection, "refused\ttoo-often") end,
         ["cut off"] = function(connection) connection:fail() end,
         unanswered = function() step(GameOver, 16) end,
      }) do
         Network.with(function(connections)
            start({posting = true, letters = "NEK", id = ID, waiting = "remove"})
            end_run(300)
            accept(connections[1])
            fate(connections[1])
            step(GameOver, 0)
            equal(table.concat(types(connections[1]), " "), "remove", "requests when "..name)
            if connections[1].status == "closing" then connections[1]:finish(true) end
            step(GameOver, 60)
            equal(#connections, 1, "connections on the game over screen when "..name)
            Title.enter()
            step(Title, 0)
            accept(connections[2])
            equal(table.concat(types(connections[2]), " "), "remove", "requests afterwards when "..name)
         end)
      end
   end,

   ["posting again while the removal waits for its answer keeps the next score"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         stop_posting()
         accept(connections[2])
         start_posting()
         end_run(300)
         equal(table.concat(types(connections[2]), " "), "remove", "requests")
         reply(connections[2], REMOVED)
         equal(table.concat(types(connections[2]), " "), "remove post", "requests after the answer")
      end)
   end,

   ["picking other letters while a removal waits keeps the score that waits behind it"] = function()
      Network.with(function(connections)
         start({posting = true, letters = "NEK", id = ID, waiting = "remove"})
         end_run(300)
         Title.enter()
         press("down")
         change_letters()
         accept(connections[1])
         reply(connections[1], REMOVED)
         equal(table.concat(types(connections[1]), " "), "remove post", "requests")
      end)
   end,

   ["stopping after other letters removes the entry whichever answer comes first"] = function()
      Network.with(function(connections)
         open_high_scores()
         answer_list(connections[1])
         change_letters()
         accept(connections[2])
         stop_posting()
         reply(connections[2], WITH_OWN)
         equal(table.concat(types(connections[2]), " "), "letters remove", "requests")
         equal(Identity.load(Save.read()).waiting, "remove", "waiting change")
         reply(connections[2], REMOVED)
         equal(Identity.load(Save.read()).waiting, nil, "waiting change in the end")
      end)
   end,

   ["a player who once said no can start posting here, and picks letters"] = function()
      Network.with(function(connections)
         open_high_scores({posting = false})
         connections[1]:fail()
         assert_shown("Posting: off")
         press("button")
         assert_shown("Post your scores online?")
         press("left", "button")
         assert_shown("Sign with three letters")
         press("button", "button", "button", "button")
         assert_shown("Posting: AAA")
         equal(#Identity.load(Save.read()).id, 32, "saved id")
         equal(#connections, 1, "connections")
      end)
   end,

   ["answering no, or going back, changes nothing"] = function()
      Network.with(function(connections)
         open_high_scores()
         connections[1]:fail()
         press("button", "right", "button", "right", "button")
         assert_shown("Posting: NEK")
         press("button", "right", "right", "button")
         assert_shown("Posting: NEK")
         open_high_scores({posting = false})
         connections[2]:fail()
         press("button", "right", "button")
         assert_shown("Posting: off")
         equal(#connections, 2, "connections")
      end)
   end,

   ["taps alone open the high scores, change the letters, stop and start again"] = function()
      Network.with(function(connections)
         start()
         Network.tap(Title, "High scores")
         connections[1]:fail()
         Network.tap_at(Title, 160, 170)
         assert_shown("Posting: NEK")
         Network.tap(Title, "Posting: NEK")
         Network.tap(Title, "Letters")
         Network.tap_at(Title, 90, 149)
         Network.tap(Title, "OK")
         assert_shown("Posting: OEK")
         Network.tap(Title, "Posting: OEK")
         Network.tap(Title, "Stop posting")
         Network.tap(Title, "Yes")
         assert_shown("Posting: off")
         Network.tap(Title, "Posting: off")
         Network.tap(Title, "Yes")
         assert_shown("Posting: OEK")
         Network.tap(Title, "Posting: OEK")
         Network.tap(Title, "Back")
         Network.tap(Title, "Play: ")
         Network.tap(Title, "Play: ")
         equal(State.next_scene, "game_play", "scene")
      end)
   end,

   ["the arrows stay in the panel while it is open"] = function()
      Network.with(function()
         open_high_scores()
         State.records.max_wave = 5
         press("button", "right", "up", "down")
         equal(State.selected_wave, 1, "wave")
         assert_shown("Stop posting")
      end)
   end,

   ["a waiting change that can't be right is forgotten"] = function()
      for i, case in ipairs({
         {posting = true, letters = "NEK", id = ID, waiting = "text"},
         {posting = true, letters = "NEK", id = ID, waiting = {}},
         {posting = true, id = ID, waiting = "letters"},
         {posting = false, waiting = "remove"},
         {posting = false, letters = "NEK", id = "short", waiting = "remove"},
      }) do
         neko.save({identity = case})
         equal(Identity.load(Save.read()).waiting, nil, "waiting change in save "..i)
      end
      neko.save({identity = {posting = "yes", id = ID, waiting = "remove"}})
      equal(Identity.load(Save.read()).waiting, "remove", "removal beside a damaged answer")
   end,
}
