local Clock = require("src.clock")
local Helper = require("tests.helper")

local FRAME = 1 / 240 -- max_fps in main.lua

-- The times between the frames that the engine runs in the browser on a display
-- with this refresh rate: at most 240 a second, each on a refresh. A copy of the
-- engine's src/frame_pacer.rs. `jitter` moves every other refresh by that much.
local function web_frames(hz, seconds, jitter)
   local frames, owed, last_refresh, last_frame = {}, 0, 0, 0
   for i = 1, hz * seconds do
      local now = i / hz + (i % 2 == 0 and jitter or 0)
      owed += now - last_refresh
      last_refresh = now
      if owed >= FRAME * 0.8 then
         owed -= FRAME
         if owed >= FRAME then owed = 0 end
         frames[#frames + 1] = now - last_frame
         last_frame = now
      end
   end
   return frames
end

local Tests = {}

function Tests.the_game_runs_at_the_same_speed_on_every_display()
   for _, hz in ipairs({50, 60, 75, 90, 100, 120, 144, 165, 240}) do
      local total, owed = 0, 0
      for _, dt in ipairs(web_frames(hz, 60, 0.0005)) do
         local steps
         steps, owed = Clock.advance(owed, dt)
         total += steps
      end
      if math.abs(total - 3600) > 1 then
         error(string.format("%d Hz: expected 3600 steps in a minute, got %d", hz, total))
      end
   end
end

function Tests.steps_and_progress_add_up_to_the_time_passed()
   for _, hz in ipairs({50, 60, 75, 100, 144, 240}) do
      local total, owed, time = 0, 0, 0
      for _, dt in ipairs(web_frames(hz, 2, 0.0005)) do
         local steps
         steps, owed = Clock.advance(owed, dt)
         total += steps
         time += dt
         Helper.near(total + Clock.progress(owed), time * 60, hz.." Hz, steps")
      end
   end
end

function Tests.a_long_stall_is_not_caught_up()
   local steps, owed = Clock.advance(0, 0.1)
   Helper.equal(steps, 4, "steps after a stall")
   Helper.near(Clock.progress(owed), 0, "time left over")
end

return Tests
