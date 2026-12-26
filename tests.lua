-- Test entry point: runs tests/*_test.lua inside the real engine, then quits.
-- Use ./run_tests.sh, which turns the summary line into an exit code.
local Config = require("src.config")

local SUITES = {
   "clock", "view", "fsm", "field", "waves", "difficulty", "player", "ship_shape", "ship_motion", "enemy", "boss", "combat",
   "powerup", "treasure", "slow_motion", "progression", "vfx", "stars", "breakup", "ship_destruction",
}

function _config()
   return {
      name = "OBSI tests", game_id = "com.kc00l.obsi.tests",
      game_width = Config.SCREEN.width, game_height = Config.SCREEN.height,
      sprite_size = 16,
   }
end

function _init()
   local passed, failed = 0, 0
   for _, suite in ipairs(SUITES) do
      local tests = require("tests."..suite.."_test")
      local names = {}
      for name in pairs(tests) do names[#names + 1] = name end
      table.sort(names)
      for _, name in ipairs(names) do
         local ok, message = xpcall(tests[name], debug and debug.traceback or tostring)
         if ok then
            passed = passed + 1
         else
            failed = failed + 1
            print("FAIL "..suite..": "..name.."\n"..tostring(message))
         end
      end
   end
   print(string.format("TESTS %s: %d passed, %d failed", failed == 0 and "OK" or "FAILED", passed, failed))
end

function _update()
   neko.quit()
end

function _draw() end
