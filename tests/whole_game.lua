local Clock = require("src.clock")
local H = require("tests.helper")

local WholeGame = {}

local CALLBACKS = {"_config", "_init", "_update", "_draw"}

---@return table<string, function> callbacks of main.lua, without replacing those of the tests
local function load_main()
   local own, game = {}, {}
   for _, name in ipairs(CALLBACKS) do own[name] = _G[name] end
   require("main")
   for _, name in ipairs(CALLBACKS) do game[name], _G[name] = _G[name], own[name] end
   return game
end

local main = load_main()

---Starts the game on the title, with every scene and what leads from one to the next.
---@param saved table<string, any>? the save, empty by default
function WholeGame.start(saved)
   neko.save(saved or {})
   main._init()
end

---@param seconds number at least one step
---@param pressed PressedInputs? what goes down in the first step
function WholeGame.play(seconds, pressed)
   State.input.pressed = pressed or {}
   State.accumulator = Clock.STEP / 2
   for _ = 1, math.max(math.floor(seconds * 60 + 0.5), 1) do main._update(Clock.STEP) end
end

---@param pressed PressedInputs
function WholeGame.press(pressed)
   WholeGame.play(0, pressed)
end

---@return string texts on the screen, one a line
function WholeGame.texts()
   return H.texts({draw = main._draw})
end

---@param text string
---@return boolean
function WholeGame.shows(text)
   return H.find_text({draw = main._draw}, text) ~= nil
end

return WholeGame
