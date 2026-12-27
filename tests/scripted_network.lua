local H = require("tests.helper")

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

return ScriptedNetwork
