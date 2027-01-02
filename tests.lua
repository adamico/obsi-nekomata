-- Test entry point: runs tests/*_test.lua inside the real engine, then quits.
-- Use ./run_tests.sh, which turns the summary line into an exit code.
local Config = require("src.config")

local SUITES = {
   "clock", "view", "fsm", "field", "waves", "difficulty", "player", "ship_shape", "ship_motion", "ship_entry",
   "enemy", "boss", "boss_music", "combat", "powerup", "treasure", "slow_motion", "progression", "vfx", "stars",
   "breakup", "wreck", "ship_destruction", "sound_effect", "sound_level", "danger_sound", "reward_sound", "menu_sound", "song",
   "jingle", "sound_test_page", "save", "online", "posting", "offline", "leaving", "attract", "tutorial", "demo",
   "demo_boss", "bot", "game", "title", "title_only", "touch_hint", "secret_code", "boss_message",
   "achievement", "achievement_screen",
}

function _config()
   return {
      name = "OBSI tests", game_id = "com.kc00l.obsi.tests",
      game_width = Config.SCREEN.width, game_height = Config.SCREEN.height,
      sprite_size = 16, network = true,
   }
end

function _init()
   Run = {suite = 0, passed = 0, failed = 0}
end

---@param suite string
local function run_suite(suite)
   local tests = require("tests."..suite.."_test")
   local names = {}
   for name in pairs(tests) do names[#names + 1] = name end
   table.sort(names)
   for _, name in ipairs(names) do
      local ok, message = xpcall(tests[name], debug and debug.traceback or tostring)
      if ok then
         Run.passed += 1
      else
         Run.failed += 1
         print("FAIL "..suite..": "..name.."\n"..tostring(message))
      end
   end
end

---Runs one suite a frame.
function _update()
   Run.suite += 1
   if SUITES[Run.suite] then
      run_suite(SUITES[Run.suite])
      return
   end
   print(string.format("TESTS %s: %d passed, %d failed", Run.failed == 0 and "OK" or "FAILED", Run.passed, Run.failed))
   neko.quit()
end

function _draw() end
