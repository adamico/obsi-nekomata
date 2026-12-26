-- State machines from a string DSL:
--    "event:src>dst,event:src|src2>dst,event:*>dst"
--
-- A machine is built in module code and holds no state of its own: each owner
-- keeps the name of its state in `owner.state`. That way a live reload picks up
-- edited transitions and callbacks while the owners in State carry on.
local Fsm = {}
Fsm.__index = Fsm

-- `on_enter` maps a state name to a function(owner, from).
function Fsm.new(spec, on_enter)
   local transitions = {}
   for event, sources, target in spec:gmatch("([%w_]+):([%w_|*]+)>([%w_]+)") do
      transitions[event] = transitions[event] or {}
      for source in sources:gmatch("[^|]+") do transitions[event][source] = target end
   end
   return setmetatable({transitions = transitions, on_enter = on_enter or {}}, Fsm)
end

-- Returns the new state, or nil when the event does nothing in this state.
function Fsm:send(owner, event)
   local by_source = self.transitions[event]
   if not by_source then error("unknown event: "..tostring(event), 2) end
   local from = owner.state
   local target = by_source[from] or by_source["*"]
   if not target or target == from then return nil end
   owner.state = target
   local callback = self.on_enter[target]
   if callback then callback(owner, from) end
   return target
end

return Fsm
