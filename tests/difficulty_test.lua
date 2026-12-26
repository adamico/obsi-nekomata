-- Numbers worked out by hand from the formula, for an early wave, a late
-- one and one past the tenth.
local Difficulty = require("src.difficulty")
local H = require("tests.helper")
local equal, near, step = H.equal, H.near, H.step

local EXPECTED = {
   [1] = {
      dive_chance = 0.175, dive_rate = 345 / 60, shoot_rate = 693 / 60, dive_speed = 96, bullet_speed = 132,
      boss_health = 50, boss_shoot_rate = 20 / 60, boss_spawn_rate = 45 / 60,
   },
   [9] = {
      dive_chance = 0.375, dive_rate = 225 / 60, shoot_rate = 477 / 60, dive_speed = 144, bullet_speed = 132,
      boss_health = 50, boss_shoot_rate = 20 / 60, boss_spawn_rate = 45 / 60,
   },
   [14] = {
      dive_chance = 0.42, dive_rate = 200 / 60, shoot_rate = 430 / 60, dive_speed = 156, bullet_speed = 144,
      boss_health = 62.5, boss_shoot_rate = 18 / 60, boss_spawn_rate = 40.5 / 60,
   },
   -- far enough for every value with a limit to have reached it
   [2510] = {
      dive_chance = 0.8, dive_rate = 60 / 60, shoot_rate = 180 / 60, dive_speed = 240, bullet_speed = 240,
      boss_health = 3175, boss_shoot_rate = 10 / 60, boss_spawn_rate = 22.5 / 60,
   },
}
local PLAYED = {1, 9, 14}
local WARNING = 31

local function active(kind, x)
   return H.place(kind, "active", x)
end

-- Frames until `done` holds, or nil if it takes longer than `limit`.
local function frames_until(limit, done)
   for frame = 1, limit do
      step(1)
      if done() then return frame end
   end
end

return {
   ["every value follows the formula"] = function()
      for wave, values in pairs(EXPECTED) do
         for name, value in pairs(values) do
            assert(math.abs(Difficulty.value(name, wave) - value) < 1e-9, name.." in wave "..wave)
         end
      end
   end,

   ["shooters shoot more often, and faster, in later waves"] = function()
      for _, wave in ipairs(PLAYED) do
         local game = H.new_game(wave)
         active("p", 20)
         local wait = frames_until(800, function() return #game.bullets > 0 end)
         near(wait, EXPECTED[wave].shoot_rate * 60 + WARNING, "wave "..wave)
         local y = game.bullets[1].y
         step(1)
         near(game.bullets[1].y - y, EXPECTED[wave].bullet_speed / 60, "wave "..wave)
      end
   end,

   ["aimed shots are as fast as the others"] = function()
      for _, wave in ipairs(PLAYED) do
         local game = H.new_game(wave)
         active("P", 60).step = 2
         step(WARNING)
         local bullet = game.bullets[1]
         near(math.sqrt(bullet.vx ^ 2 + bullet.vy ^ 2), EXPECTED[wave].bullet_speed, "wave "..wave)
      end
   end,

   ["divers wait less, and dive faster, in later waves"] = function()
      for _, wave in ipairs(PLAYED) do
         H.new_game(wave)
         local e = active("k", 20)
         local wait = frames_until(1000, function() return e.state == "diving" end)
         assert(wait >= EXPECTED[wave].dive_rate * 60 + WARNING, "dived too soon in wave "..wave)
         local y = e.y
         step(1)
         near(e.y - y, EXPECTED[wave].dive_speed / 60, "wave "..wave)
      end
   end,

   ["elite shooters wait 0.7 times as long as normal ones"] = function()
      -- 0.7 * 693, 477 and 430, in whole frames
      for wave, idle in pairs({[1] = 486, [9] = 334, [14] = 301}) do
         local game = H.new_game(wave)
         active("P", 20)
         local wait = frames_until(800, function() return #game.bullets > 0 end)
         equal(wait, idle + WARNING, "wave "..wave)
         assert(game.bullets[1].vx > 0, "not aimed at the ship")
      end
   end,

   ["elite divers wait 0.8 times as long as normal ones"] = function()
      -- enough of them for one to pass its dive roll on the first try
      local count = 300
      local IDLES = {k = {[1] = 345, [9] = 225, [14] = 200}, K = {[1] = 276, [9] = 180, [14] = 160}}
      for kind, waves in pairs(IDLES) do
         for wave, idle in pairs(waves) do
            H.new_game(wave)
            local divers = {}
            for i = 1, count do divers[i] = active(kind, 20) end
            local wait = frames_until(800, function()
               for _, e in ipairs(divers) do
                  if e.state == "diving" then return true end
               end
            end)
            equal(wait, idle + WARNING, kind.." in wave "..wave)
         end
      end
   end,

   ["divers hesitate less in later waves"] = function()
      local count = 2000
      for _, wave in ipairs(PLAYED) do
         H.new_game(wave)
         local divers = {}
         for i = 1, count do
            divers[i] = active("k", 20)
            divers[i].step = 2
         end
         step(WARNING)
         local diving = 0
         for _, e in ipairs(divers) do
            if e.state == "diving" then diving = diving + 1 end
         end
         -- five standard deviations at most
         assert(math.abs(diving / count - EXPECTED[wave].dive_chance) < 0.06, diving.." dived in wave "..wave)
      end
   end,

   ["the first action comes within half an idle time"] = function()
      for _ = 1, 20 do
         local game = H.new_game(1)
         H.place("p", "waiting")
         game.formation_ready = true
         local wait = frames_until(800, function() return #game.bullets > 0 end)
         assert(wait <= 347 + WARNING + 1, "first shot after "..wait)
      end
   end,

   ["a diver back in the formation idles for half the time at most"] = function()
      for _ = 1, 20 do
         H.new_game(1)
         local e = H.place("k", "returning", 20)
         local wait = frames_until(1000, function() return e.state == "active" and e.timers.warning end)
         -- up to half an idle time, then a roll that nearly always passes within 60
         assert(wait <= 173 + 60, "idled for "..wait)
      end
   end,
}
