local Config = require("src.config")
local Difficulty = require("src.difficulty")
local H = require("tests.helper")
local equal, near, step, steps = H.equal, H.near, H.step, H.steps

---@type integer[] an early Wave, a late one and one of the second Cycle
local PLAYED = {1, 9, 14}
---@type integer from the end of an idle to the shot or dive after its Attack Warning
local STEPS_TO_ACTION = steps(Config.ENEMY.warning_duration) + 1

---@type table<string, integer> 1 for what grows as the game gets harder, -1 for what shrinks
local HARDER = {
   dive_chance = 1, dive_rate = -1, shoot_rate = -1, dive_speed = 1, bullet_speed = 1,
   boss_health = 1, boss_shoot_rate = -1, boss_spawn_rate = -1,
}

local function active(kind, x)
   return H.place(kind, "active", x)
end

---@param growth DifficultyGrowth
---@param expected table<integer, number> values by Wave
local function check_growth(growth, expected)
   for wave, value in pairs(expected) do near(Difficulty.scale(growth, wave), value, "wave "..wave) end
end

---@param kind string
---@param wave integer
---@return integer steps from the start of a Shooter's first idle to its shot
---@return Bullet shot
local function wait_for_shot(kind, wave)
   local game = H.new_game(wave)
   active(kind, 20)
   local wait = H.step_until(function() return #game.bullets > 0 end, 2000)
   return wait, game.bullets[1]
end

---@param kind string
---@param wave integer
---@return integer steps from the start of an idle to the first dive of many Divers
local function wait_for_dive(kind, wave)
   H.new_game(wave)
   local divers = {}
   for i = 1, 100 do divers[i] = active(kind, 20) end
   return H.step_until(function()
      for _, e in ipairs(divers) do
         if e.state == "diving" then return true end
      end
   end, 2000)
end

---@param elite string
---@param normal string
---@param rate string a key of Config.DIFFICULTY
---@param wait_for fun(kind: string, wave: integer): integer
local function check_elite_wait(elite, normal, rate, wait_for)
   local idle = Config.ENEMIES[elite].behavior[1]
   equal(idle[2], rate)
   for _, wave in ipairs(PLAYED) do
      local wait = wait_for(elite, wave)
      equal(wait, steps(Difficulty.value(rate, wave) * idle[3]) + STEPS_TO_ACTION, elite.." in wave "..wave)
      assert(wait < wait_for(normal, wave), elite.." is no faster than "..normal.." in wave "..wave)
   end
end

return {
   ["growth per wave stops at the end of the first cycle"] = function()
      check_growth({base = 10, per_wave = 2}, {[1] = 12, [9] = 28, [10] = 30, [11] = 30, [35] = 30})
      check_growth({base = 10, per_wave = -0.5}, {[1] = 9.5, [10] = 5, [35] = 5})
   end,

   ["late growth follows the square root of the waves after the first cycle"] = function()
      check_growth({base = 10, late_growth = 3}, {[1] = 10, [10] = 10, [11] = 13, [14] = 16, [35] = 25})
   end,

   ["growth per cycle counts from the first one"] = function()
      check_growth({base = 10, per_cycle = 5}, {[1] = 15, [10] = 15, [11] = 20, [20] = 20, [21] = 25})
   end,

   ["every kind of growth adds up"] = function()
      check_growth({base = 10, per_wave = 2, late_growth = 3, per_cycle = 5}, {[1] = 17, [9] = 33, [14] = 46})
   end,

   ["growth stops at its limits"] = function()
      check_growth({base = 10, per_wave = 2, max = 15}, {[2] = 14, [3] = 15, [2510] = 15})
      check_growth({base = 10, per_wave = -2, min = 5}, {[2] = 6, [3] = 5, [2510] = 5})
   end,

   ["no wave is easier than the one before, and the second cycle is harder than the first"] = function()
      for name in pairs(Config.DIFFICULTY) do
         local sign = assert(HARDER[name], "is more or less of "..name.." harder?")
         for wave = 2, 40 do
            local change = (Difficulty.value(name, wave) - Difficulty.value(name, wave - 1)) * sign
            assert(change >= 0, name.." is easier in wave "..wave)
         end
         for wave = 1, Config.WAVES_PER_CYCLE do
            local change = Difficulty.value(name, wave + Config.WAVES_PER_CYCLE) - Difficulty.value(name, wave)
            assert(change * sign > 0, name.." isn't harder a cycle after wave "..wave)
         end
      end
   end,

   ["everything but the boss's health stops growing, with waits above zero and chances up to one"] = function()
      for name in pairs(Config.DIFFICULTY) do
         local value = Difficulty.value(name, 2510)
         if name ~= "boss_health" then near(Difficulty.value(name, 5000), value, name.." in wave 5000") end
         assert(value > 0, name.." falls to "..value)
      end
      assert(Difficulty.value("dive_chance", 2510) <= 1, "a chance above one")
      assert(Difficulty.value("boss_health", 5000) > Difficulty.value("boss_health", 2510), "no tougher Boss")
   end,

   ["shooters shoot more often in later waves, at the wave's bullet speed"] = function()
      local last_wait = math.huge
      for _, wave in ipairs(PLAYED) do
         local wait, shot = wait_for_shot("p", wave)
         equal(wait, steps(Difficulty.value("shoot_rate", wave)) + STEPS_TO_ACTION, "wave "..wave)
         assert(wait < last_wait, "no sooner in wave "..wave)
         last_wait = wait
         local y = shot.y
         step(1)
         near(shot.y - y, Difficulty.value("bullet_speed", wave) / 60, "wave "..wave)
      end
   end,

   ["aimed shots are as fast as the others"] = function()
      for _, wave in ipairs(PLAYED) do
         local game = H.new_game(wave)
         active("P", 60).step = 2
         step(STEPS_TO_ACTION)
         local bullet = game.bullets[1]
         near(math.sqrt(bullet.vx ^ 2 + bullet.vy ^ 2), Difficulty.value("bullet_speed", wave), "wave "..wave)
      end
   end,

   ["divers wait less, and dive faster, in later waves"] = function()
      local last_wait, last_speed = math.huge, 0
      for _, wave in ipairs(PLAYED) do
         local wait = wait_for_dive("k", wave)
         equal(wait, steps(Difficulty.value("dive_rate", wave)) + STEPS_TO_ACTION, "wave "..wave)
         H.new_game(wave)
         local e = H.place("k", "diving", 20)
         local y = e.y
         step(1)
         local speed = (e.y - y) * 60
         near(speed, Difficulty.value("dive_speed", wave), "wave "..wave)
         assert(wait < last_wait and speed > last_speed, "no harder in wave "..wave)
         last_wait, last_speed = wait, speed
      end
   end,

   ["elite shooters wait less than normal ones, by their scale, and aim"] = function()
      check_elite_wait("P", "p", "shoot_rate", wait_for_shot)
      local _, shot = wait_for_shot("P", 1)
      assert(shot.vx > 0, "not aimed at the ship")
   end,

   ["elite divers wait less than normal ones, by their scale"] = function()
      check_elite_wait("K", "k", "dive_rate", wait_for_dive)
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
         step(STEPS_TO_ACTION)
         local diving = 0
         for _, e in ipairs(divers) do
            if e.state == "diving" then diving = diving + 1 end
         end
         -- five standard deviations at most
         local chance = Difficulty.value("dive_chance", wave)
         assert(math.abs(diving / count - chance) < 0.06, diving.." dived in wave "..wave)
      end
   end,

   ["the first action comes within half an idle time"] = function()
      local longest_idle = steps(Difficulty.value("shoot_rate", 1) / 2)
      for _ = 1, 20 do
         local game = H.new_game(1)
         H.place("p", "waiting")
         game.formation_ready = true
         local wait = H.step_until(function() return #game.bullets > 0 end, 800)
         assert(wait <= longest_idle + STEPS_TO_ACTION + 1, "first shot after "..wait)
      end
   end,

   ["a diver back in the formation idles for half the time at most"] = function()
      local longest_idle = steps(Difficulty.value("dive_rate", 1) / 2)
      for _ = 1, 20 do
         H.new_game(1)
         local e = H.place("k", "returning", 20)
         local wait = H.step_until(function() return e.state == "active" and e.timers.warning end, 1000)
         -- up to half an idle time, then a roll that nearly always passes within 60
         assert(wait <= longest_idle + 60, "idled for "..wait)
      end
   end,
}
