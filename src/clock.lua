-- The game always advances in whole 1/60 s steps, whatever the display does,
-- so that a run plays the same on all of them. What moves is drawn between its
-- places in the last two steps (View.position), so it moves evenly at any refresh
-- rate, up to one step late.
local Clock = {}

Clock.STEP = 1 / 60 -- seconds

local STEP = Clock.STEP
local MAX_STEPS = 4 -- in one rendered frame, so a stall doesn't make the game race

-- Returns how many steps to run in a rendered frame that took `dt` seconds, and
-- the new `owed`: the time still to be played, to pass in with the next frame.
function Clock.advance(owed, dt)
   owed = math.min(owed + dt, STEP * MAX_STEPS)
   local steps = 0
   while owed >= STEP do
      owed -= STEP
      steps += 1
   end
   return steps, owed
end

-- How far the time is into the next step, from 0 to 1.
function Clock.progress(owed)
   return owed / STEP
end

return Clock
