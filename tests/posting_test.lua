local GameOver = require("src.scenes.game_over")
local H = require("tests.helper")
local Identity = require("src.identity")
local Input = require("src.input")
local Leaderboard = require("src.leaderboard")
local Network = require("tests.scripted_network")
local Online = require("src.online")
local Title = require("src.scenes.title")
local View = require("src.view")
local equal = H.equal

local ID = ("0123456789abcdef"):rep(2)
local LISTED = "list\nentry\t1\tNEK\t48000\nentry\t2\tOMA\t44250"

---@param scene table
---@param seconds number
---@param pressed table<string, any>? what goes down in the first step, as in State.input
local function step(scene, seconds, pressed)
   State.input.pressed = pressed or {}
   for _ = 1, math.max(math.floor(seconds * 60 + 0.5), 1) do
      Online.update(State.online, 1 / 60)
      scene.update(1 / 60)
      State.input.pressed = {}
   end
end

---@param ... string names in State.input.pressed, each in a step of its own
local function press(...)
   for _, name in ipairs({...}) do step(GameOver, 0, {[name] = true}) end
end

---@param scene table
---@return DrawCall[]
local function texts_of(scene)
   local texts = {}
   for _, call in ipairs(H.record_draws(scene.draw)) do
      if call.text then texts[#texts + 1] = call end
   end
   return texts
end

---@param scene table
---@param text string
---@return boolean
local function shows(scene, text)
   for _, call in ipairs(texts_of(scene)) do
      if call.text:find(text, 1, true) then return true end
   end
   return false
end

---@param scene table
---@param x number
---@param y number
local function tap_at(scene, x, y)
   step(scene, 0, {button = true, tap = {x = x, y = y}})
end

---Taps the middle of a text. Texts have no width in the tests.
---@param scene table
---@param text string
local function tap(scene, text)
   for _, call in ipairs(texts_of(scene)) do
      if call.text:find(text, 1, true) then return tap_at(scene, call.x, call.y + 6) end
   end
   error(text.." isn't shown", 2)
end

---@param saved table what the save holds when the game starts
---@param score integer
local function end_run(saved, score)
   neko.save(saved)
   H.new_game()
   State.online = Online.load()
   State.identity = Identity.load()
   State.game.score = score
   GameOver.enter()
end

---@param connection ScriptedConnection
---@return string request without white space
local function request(connection)
   return (connection.sent[#connection.sent]:gsub("%s", ""))
end

---@param connection ScriptedConnection
---@param text string
local function answer(connection, text)
   connection:accept()
   step(GameOver, 0)
   connection:answer(text)
   step(GameOver, 0)
   connection:finish(true)
   step(GameOver, 0)
end

---Answers while another scene plays.
---@param connection ScriptedConnection
---@param text string
local function answer_online(connection, text)
   connection:accept()
   Online.update(State.online, 1 / 60)
   connection:answer(text)
   Online.update(State.online, 1 / 60)
   connection:finish(true)
   Online.update(State.online, 1 / 60)
end

return {
   ["a player who agrees picks three letters, then the score goes out and the rank shows"] = function()
      Network.with(function(connections)
         end_run({}, 1200)
         local game = State.game
         game.start_wave, game.wave, game.seconds = 4, 6, 95.7
         step(GameOver, 1)
         assert(shows(GameOver, "Post your scores online?"), "no question")
         press("left", "button")
         press("up", "button", "down", "button", "up", "up", "button")
         equal(#connections, 0, "connections before the letters are confirmed")
         press("button")
         equal(#connections, 1, "connections")
         connections[1]:accept()
         step(GameOver, 0)
         local sent = request(connections[1])
         for _, field in ipairs({
            '"type":"post"', '"rules":2', '"letters":"BZC"', '"score":1200', '"start_wave":4', '"wave":6', '"seconds":95',
         }) do
            assert(sent:find(field, 1, true), field.." isn't in "..sent)
         end
         assert(sent:find('"player":"'..("%x"):rep(32)..'"'), "no player id in "..sent)
         connections[1]:answer(LISTED.."\nown\t37\t1200")
         step(GameOver, 0)
         assert(shows(GameOver, "Online rank: 37"), "no rank")
      end)
   end,

   ["a player who says no sends nothing and isn't asked again"] = function()
      Network.with(function(connections)
         end_run({}, 1200)
         step(GameOver, 1)
         press("right", "button")
         assert(shows(GameOver, "Button: restart"), "the usual screen isn't back")
         end_run(neko.load(), 1500)
         step(GameOver, 2)
         assert(not shows(GameOver, "Post your scores"), "asked again")
         press("button")
         equal(State.next_scene, "game_play", "scene")
         equal(#connections, 0, "connections")
      end)
   end,

   ["mashing the button gives no answer, and the arrows must mark one first"] = function()
      Network.with(function(connections)
         end_run({}, 1200)
         for _ = 1, 20 do
            press("left", "button")
            step(GameOver, 0.15)
         end
         equal(State.identity.posting, nil, "answer while mashing")
         step(GameOver, 1)
         press("button", "button")
         equal(State.identity.posting, nil, "answer without a mark")
         equal(#connections, 0, "connections")
         equal(State.next_scene, nil, "scene")
      end)
   end,

   ["confirming the letters twice doesn't start a new run before the rank shows"] = function()
      Network.with(function()
         end_run({identity = {posting = true, id = ID}}, 1200)
         step(GameOver, 1)
         press("button", "button", "button", "button", "button")
         equal(State.identity.letters, "AAA", "letters")
         equal(State.next_scene, nil, "scene")
      end)
   end,

   ["taps alone answer, pick the letters, and lead to the ranks"] = function()
      Network.with(function(connections)
         end_run({}, 1200)
         tap(GameOver, "Yes")
         equal(State.identity.posting, nil, "answer to an early tap")
         step(GameOver, 1)
         tap_at(GameOver, 160, 60)
         equal(State.identity.posting, nil, "answer to a tap beside the buttons")
         tap(GameOver, "Yes")
         for x, y in pairs({[90] = 149, [130] = 197}) do tap_at(GameOver, x, y) end
         tap_at(GameOver, 170, 149)
         tap_at(GameOver, 170, 149)
         tap(GameOver, "OK")
         answer(connections[1], LISTED.."\nown\t37\t1200")
         assert(request(connections[1]):find('"letters":"BZC"', 1, true), request(connections[1]))
         step(GameOver, 1)
         tap_at(GameOver, 90, 230)
         equal(State.next_scene, "title", "scene")

         State.next_scene = nil
         Title.enter()
         tap(Title, "High scores")
         equal(State.next_scene, nil, "scene after a tap on the high scores")
         assert(shows(Title, "Your rank: 37   Best: 1200"), "no rank in the high scores")
         tap(Title, "Play: ")
         equal(State.next_scene, nil, "scene after a tap back to the first line")
         tap(Title, "Play: ")
         equal(State.next_scene, "game_play", "scene after a tap on the marked line")
      end)
   end,

   ["a tap or click is the button, at its place in the field"] = function()
      local state = Input.new()
      local never = function() return false end
      H.with_patched(input, {
         mouse = function() return 100, 50 end, mouse_pressed = function() return true end, mouse_held = never,
         pressed = never, held = never, key_pressed = never, key_held = never,
      }, function() Input.poll(state) end)
      equal(state.pressed.button, true, "button")
      equal(state.pressed.tap.x..","..state.pressed.tap.y, "20,35", "place")
      equal(select(2, View.from_screen(0, 0)), -15, "top of the screen")
   end,

   ["a player who agreed is never asked again, and signs with the same letters"] = function()
      Network.with(function(connections)
         end_run({identity = {posting = true, letters = "NEK", id = ID}}, 900)
         assert(not shows(GameOver, "Post your scores"), "asked again")
         answer(connections[1], LISTED.."\nown\t14\t1200")
         local sent = request(connections[1])
         assert(sent:find('"letters":"NEK"', 1, true) and sent:find('"player":"'..ID..'"', 1, true), sent)
         assert(shows(GameOver, "Online rank: 14   Best: 1200"), "no rank with the better score")
      end)
   end,

   ["a player who quit before picking letters picks them after the next run"] = function()
      Network.with(function(connections)
         end_run({}, 1200)
         step(GameOver, 1)
         press("left", "button")
         end_run(neko.load(), 700)
         assert(shows(GameOver, "Sign with three letters"), "no letter picker")
         equal(#connections, 0, "connections")
      end)
   end,

   ["left goes back to an earlier letter"] = function()
      Network.with(function()
         end_run({identity = {posting = true, id = ID}}, 1200)
         step(GameOver, 1)
         press("button", "button", "left", "left", "left", "down", "right", "right", "right", "right", "button")
         equal(State.identity.letters, "ZAA", "letters")
      end)
   end,

   ["a run without points is neither asked about nor sent"] = function()
      Network.with(function(connections)
         end_run({}, 0)
         assert(not shows(GameOver, "Post your scores"), "asked")
         end_run({identity = {posting = true, letters = "NEK", id = ID}}, 0)
         equal(#connections, 0, "connections")
      end)
   end,

   ["asking for the list says who asks only once the player agreed"] = function()
      Network.with(function(connections)
         for i, case in ipairs({
            {identity = {}}, {identity = {posting = false, letters = "NEK", id = ID}},
            {identity = {posting = true, letters = "NEK", id = ID}, sent = true},
         }) do
            H.new_game()
            State.identity = case.identity
            Title.enter()
            step(Title, 0, {down = true})
            connections[i]:accept()
            step(Title, 0)
            equal(request(connections[i]):find(ID, 1, true) ~= nil, case.sent or false, "id sent in case "..i)
         end
      end)
   end,

   ["a player in the online top 10 has no line of their own"] = function()
      Network.with(function(connections)
         end_run({identity = {posting = true, letters = "OMA", id = ID}}, 100)
         answer(connections[1], LISTED.."\nown\t2\t44250")
         Title.enter()
         step(Title, 0, {down = true})
         assert(shows(Title, "2. OMA 44250"), "no entry")
         assert(not shows(Title, "Your rank"), "a line of their own")
      end)
   end,

   ["a score that is refused, cut off or can't be sent changes nothing, and game over doesn't try again"] = function()
      for _, fate in ipairs({
         function(connection) connection:fail() end,
         function(connection) answer(connection, "refused\ttoo-high") end,
         function(connection) answer(connection, "refused\ttoo-often") end,
         function(connection) answer(connection, "refused\ta reason from later") end,
         function(connection)
            connection:accept()
            step(GameOver, 0)
            connection:fail()
         end,
      }) do
         Network.with(function(connections)
            end_run({identity = {posting = true, letters = "NEK", id = ID}}, 900)
            fate(connections[1])
            step(GameOver, 60)
            equal(#connections, 1, "connections")
            assert(not shows(GameOver, "Online rank"), "a rank")
            press("button")
            equal(State.next_scene, "game_play", "scene")
         end)
      end
   end,

   ["refused letters are asked for again, then the score goes out with the new ones"] = function()
      Network.with(function(connections)
         end_run({identity = {posting = true, letters = "KKK", id = ID}}, 1200)
         answer(connections[1], "refused\tletters")
         assert(shows(GameOver, "Those letters are refused"), "the player isn't told")
         assert(not shows(GameOver, "Button: restart"), "the results are still there")
         press("button", "button", "button", "button")
         equal(#connections, 1, "connections while the button is still busy")
         step(GameOver, 1)
         press("up", "button", "button", "button", "button")
         equal(#connections, 2, "connections")
         answer(connections[2], LISTED.."\nown\t37\t1200")
         local sent = connections[2].sent[1]:gsub("%s", "")
         assert(sent:find('"letters":"LKK"', 1, true) and sent:find('"score":1200', 1, true), sent)
         assert(shows(GameOver, "Online rank: 37"), "no rank")
         equal(Identity.load().letters, "LKK", "saved letters")
      end)
   end,

   ["letters that are refused twice are asked for twice"] = function()
      Network.with(function(connections)
         end_run({identity = {posting = true, letters = "KKK", id = ID}}, 1200)
         for i = 1, 2 do
            answer(connections[i], "refused\tletters")
            assert(shows(GameOver, "Those letters are refused"), "not asked after refusal "..i)
            step(GameOver, 1)
            press("up", "button", "button", "button", "button")
         end
         equal(#connections, 3, "connections")
      end)
   end,

   ["letters that were refused can't be confirmed again, also after a restart"] = function()
      Network.with(function(connections)
         end_run({identity = {posting = true, letters = "KKK", id = ID}}, 1200)
         answer(connections[1], "refused\tletters")
         step(GameOver, 1)
         press("button", "button", "button", "button", "button")
         assert(shows(GameOver, "Those letters are refused"), "the player isn't told")
         end_run(neko.load(), 700)
         assert(shows(GameOver, "Those letters are refused"), "the player isn't told after a restart")
         step(GameOver, 120)
         equal(#connections, 1, "connections before other letters")
         press("up", "button", "button", "button", "button")
         connections[2]:accept()
         step(GameOver, 0)
         assert(request(connections[2]):find('"score":1200', 1, true), "the better score is lost")
      end)
   end,

   ["a refusal that comes once the next run has started waits for its end"] = function()
      Network.with(function(connections)
         end_run({identity = {posting = true, letters = "KKK", id = ID}}, 1200)
         step(GameOver, 1)
         press("button")
         equal(State.next_scene, "game_play", "scene")
         State.next_scene = nil
         local online = State.online
         local game = H.new_game()
         State.online, State.identity = online, Identity.load()
         answer_online(connections[1], "refused\tletters")
         equal(State.next_scene, nil, "scene during the run")
         GameOver.enter()
         step(GameOver, 1)
         assert(not shows(GameOver, "Those letters are refused"), "asked after a run without points")
         game.score = 700
         GameOver.enter()
         assert(shows(GameOver, "Those letters are refused"), "the player isn't told")
         equal(#connections, 1, "connections")
      end)
   end,

   ["a score goes out at once, whatever the connection was doing"] = function()
      local identity = {posting = true, letters = "NEK", id = ID}
      local run = {score = 900, start_wave = 1, wave = 2, seconds = 60}
      for name, prepare in pairs({
         connecting = function() end,
         asking = function(connection)
            connection:accept()
            step(Title, 0)
         end,
         closing = function(connection)
            connection:accept()
            step(Title, 0)
            connection:answer(LISTED)
            step(Title, 0)
         end,
         pause = function(connection)
            connection:fail()
            step(Title, 0)
         end,
      }) do
         Network.with(function(connections)
            H.new_game()
            Title.enter()
            step(Title, 0, {down = true})
            prepare(connections[1])
            State.identity = identity
            Online.post(State.online, identity, run)
            if name == "connecting" then connections[1]:accept() end
            if name == "asking" then connections[1]:answer(LISTED) end
            if name == "closing" then connections[1]:finish(true) end
            step(Title, 0)
            local connection = connections[#connections]
            if #connections == 2 then
               connection:accept()
               step(Title, 0)
            end
            assert(request(connection):find('"type":"post"', 1, true), "no post when "..name)
            connection:answer(LISTED.."\nown\t14\t900")
            step(Title, 0)
            equal(State.online.posted.rank, 14, "rank when "..name)
         end)
      end
   end,

   ["a run knows its starting wave and how long it lasted, until the ship is destroyed"] = function()
      local game = H.new_game(4)
      H.step(120)
      equal(game.start_wave, 4, "starting wave")
      H.near(game.seconds, 2, "seconds")
      H.kill_everything(game)
      H.step_until(function() return game.wave == 5 end)
      local lasted = game.seconds
      assert(lasted > 4, "the time between waves counts too: "..lasted)
      equal(game.start_wave, 4, "starting wave in the next one")
      H.step_until(function() return game.player.state == "moving" end)
      H.lose_ship(game)
      lasted = game.seconds
      H.step(30)
      equal(game.seconds, lasted, "seconds after the ship's destruction")
   end,

   ["answering in an old save keeps its waves, and its scores stay out"] = function()
      Network.with(function()
         end_run({scores = {9000, 8000, 700, 60, 5}, max_wave = 4}, 1200)
         step(GameOver, 1)
         press("left", "button")
         local records = Leaderboard.load()
         equal(records.max_wave, 4, "waves")
         equal(records.scores[1], 0, "best score")
      end)
   end,

   ["a damaged identity in the save is asked for again"] = function()
      for i, saved in ipairs({
         "text", 5, {1, 2}, {posting = "yes", id = ID}, {posting = true}, {posting = true, id = "short"},
         {posting = true, id = {ID}, letters = 5}, {posting = true, id = ID:upper()},
      }) do
         neko.save({identity = saved, max_wave = 3})
         equal(Identity.load().posting, nil, "answer in save "..i)
         equal(Leaderboard.load().max_wave, 3, "waves of save "..i)
      end
      for _, letters in ipairs({"", "AB", "ABCD", "abc", "A\tB"}) do
         neko.save({identity = {posting = true, id = ID, letters = letters}})
         equal(Identity.load().letters, nil, "letters saved as "..letters)
         equal(Identity.load().posting, true, "answer beside letters saved as "..letters)
      end
   end,

   ["every player gets an id of their own, and keeps it"] = function()
      local first, second = {}, {}
      Identity.answer(first, true)
      Identity.answer(second, true)
      assert(first.id ~= second.id, "the same id twice")
      local id = first.id
      Identity.answer(first, false)
      Identity.answer(first, true)
      equal(first.id, id, "id")
      equal(Identity.load().id, id, "saved id")
      H.with_patched(io, {open = function() end}, function()
         local third, fourth = {}, {}
         Identity.answer(third, true)
         Identity.answer(fourth, true)
         assert(third.id ~= fourth.id, "the same id twice without a random device")
         equal(#third.id, 32, "length")
      end)
   end,
}
