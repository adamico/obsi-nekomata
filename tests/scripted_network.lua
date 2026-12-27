local H = require("tests.helper")
local Online = require("src.online")

---@class ScriptedConnection stands in for the engine's connection. A test plays the server's part.
---@field url string
---@field status "connecting"|"open"|"closing"|"closed"
---@field sent string[] the messages the game sent
---@field waiting Nekomata.ConnectionEvent[] events the game hasn't read
local ScriptedConnection = {}
ScriptedConnection.__index = ScriptedConnection

---@return fun(): Nekomata.ConnectionEvent?
function ScriptedConnection:events()
   return function() return table.remove(self.waiting, 1) end
end

---@param text string
---@return boolean
function ScriptedConnection:send(text)
   if self.status ~= "open" then return false end
   self.sent[#self.sent + 1] = text
   return true
end

function ScriptedConnection:close()
   if self.status == "connecting" then
      self:finish(false)
   elseif self.status == "open" then
      self.status = "closing"
   end
end

function ScriptedConnection:accept()
   self.status = "open"
   self.waiting[#self.waiting + 1] = {type = "open"}
end

---@param text string
function ScriptedConnection:answer(text)
   if self.status == "open" then
      self.waiting[#self.waiting + 1] = {type = "message", data = text, binary = false}
   end
end

---@return string request the last one that the game sent, without white space
function ScriptedConnection:last_request()
   return (self.sent[#self.sent]:gsub("%s", ""))
end

---@param clean boolean
function ScriptedConnection:finish(clean)
   self.status = "closed"
   self.waiting[#self.waiting + 1] = {type = "close", code = clean and 1000 or nil, reason = "", clean = clean}
end

function ScriptedConnection:fail()
   self.waiting[#self.waiting + 1] = {type = "error", message = "connection refused"}
   self:finish(false)
end

local ScriptedNetwork = {}

---@param run fun(connections: ScriptedConnection[]) gets the connections that the game opens, oldest first
function ScriptedNetwork.with(run)
   local connections = {}
   H.with_patched(net, {
      connect = function(url)
         local connection = setmetatable(
            {url = url, status = "connecting", sent = {}, waiting = {}}, ScriptedConnection
         )
         connections[#connections + 1] = connection
         return connection
      end,
   }, function() run(connections) end)
end

---Steps a scene and the online link, once at least.
---@param scene table
---@param seconds number
---@param pressed table<string, any>? what goes down in the first step, as in State.input
function ScriptedNetwork.step(scene, seconds, pressed)
   State.input.pressed = pressed or {}
   for _ = 1, math.max(math.floor(seconds * 60 + 0.5), 1) do
      Online.update(State.online, 1 / 60)
      scene.update(1 / 60)
      State.input.pressed = {}
   end
end

---@param scene table
---@param ... string names in State.input.pressed, each in a step of its own
function ScriptedNetwork.press(scene, ...)
   for _, name in ipairs({...}) do ScriptedNetwork.step(scene, 0, {[name] = true}) end
end

---@param scene table
---@param x number
---@param y number
function ScriptedNetwork.tap_at(scene, x, y)
   ScriptedNetwork.step(scene, 0, {button = true, tap = {x = x, y = y}})
end

---Taps the middle of a text.
---@param scene table
---@param text string
function ScriptedNetwork.tap(scene, text)
   local call = H.find_text(scene, text) or error(text.." isn't shown", 2)
   ScriptedNetwork.tap_at(scene, call.x, call.y + 6)
end

---Accepts a connection and answers its first request.
---@param connection ScriptedConnection
---@param scene table the one that plays meanwhile
---@param text string
function ScriptedNetwork.answer(connection, scene, text)
   connection:accept()
   ScriptedNetwork.step(scene, 0)
   connection:answer(text)
   ScriptedNetwork.step(scene, 0)
end

---Answers the first request of a connection, then ends it.
---@param connection ScriptedConnection
---@param scene table the one that plays meanwhile
---@param text string
function ScriptedNetwork.answer_and_finish(connection, scene, text)
   ScriptedNetwork.answer(connection, scene, text)
   connection:finish(true)
   ScriptedNetwork.step(scene, 0)
end

return ScriptedNetwork
