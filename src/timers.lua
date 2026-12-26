-- Countdown timers in seconds, kept as plain numbers in `entity.timers`.
local Timers = {}

local ROUNDING = 1e-9

function Timers.active(entity, name)
   return (entity.timers[name] or 0) > 0
end

-- Counts every timer down by `dt` seconds, and calls on_expire(entity, name) for
-- those that hit zero. Names are collected first because a callback may start
-- other timers.
function Timers.update(entity, dt, on_expire)
   local expired
   for name, left in pairs(entity.timers) do
      if left > 0 then
         entity.timers[name] = left - dt
         if left - dt < ROUNDING then
            entity.timers[name] = 0
            expired = expired or {}
            expired[#expired + 1] = name
         end
      end
   end
   if not (expired and on_expire) then return end
   table.sort(expired)
   for _, name in ipairs(expired) do on_expire(entity, name) end
end

return Timers
