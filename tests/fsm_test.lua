local Fsm = require("src.fsm")
local equal = require("tests.helper").equal

local function door(on_enter)
   return Fsm.new("open:closed|ajar>opened,close:opened>closed,smash:*>broken", on_enter)
end

return {
   ["follows transitions from any listed source"] = function()
      local owner = {state = "ajar"}
      equal(door():send(owner, "open"), "opened")
      equal(owner.state, "opened")
   end,

   ["ignores an event the state does not handle"] = function()
      local owner = {state = "closed"}
      equal(door():send(owner, "close"), nil)
      equal(owner.state, "closed")
   end,

   ["a star matches every state"] = function()
      local owner = {state = "opened"}
      door():send(owner, "smash")
      equal(owner.state, "broken")
   end,

   ["calls on_enter with the previous state"] = function()
      local seen
      door({opened = function(_, from) seen = from end}):send({state = "closed"}, "open")
      equal(seen, "closed")
   end,

   ["rejects an unknown event"] = function()
      equal(pcall(function() door():send({state = "closed"}, "opne") end), false)
   end,
}
