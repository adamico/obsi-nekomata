local Attract = require("src.attract")
local Game = require("tests.whole_game")
local GameOver = require("src.scenes.game_over")
local H = require("tests.helper")
local Input = require("src.input")
local Network = require("tests.scripted_network")
local Title = require("src.scenes.title")

---@class Devices what is down in one rendered frame. All but a resting finger went down in that frame
---@field finger integer? which finger is on the screen
---@field resting boolean? whether the finger was there before
---@field mouse boolean? the left button, which the engine also presses for a finger
---@field action integer? of a gamepad or the keyboard, as in input.BTN1
---@field key integer? as in input.KEY_SPACE

---@param devices Devices
local function poll(devices)
   local function is(field)
      return function(value) return value == devices[field] end
   end
   local function mouse() return devices.mouse or false end
   H.with_patched(input, {
      touch = function(i)
         if i == devices.finger then return 100, 50 end
      end,
      touch_held = is("finger"),
      touch_pressed = function(i) return i == devices.finger and not devices.resting end,
      mouse = function() return 100, 50 end, mouse_pressed = mouse, mouse_held = mouse,
      pressed = is("action"), held = is("action"), key_pressed = is("key"), key_held = is("key"),
   }, function() Input.poll(State.input) end)
end

local TOUCH = {finger = 1, mouse = true}

---@type table<string, Devices>
local OTHER_DEVICES = {
   ["the space bar"] = {key = input.KEY_SPACE},
   ["an arrow key"] = {key = input.KEY_UP},
   ["a gamepad's button"] = {action = input.BTN1},
   ["a gamepad's d-pad"] = {action = input.LEFT},
   ["a click"] = {mouse = true},
}

local ID = ("0123456789abcdef"):rep(2)

---@param identity table
---@param score integer
---@return table scene the game over screen, once it takes the button
local function end_run(identity, score)
   H.new_game()
   State.identity = identity
   State.game.score = score
   GameOver.enter()
   Network.step(GameOver, 1)
   return GameOver
end

---@param ... string what goes down on the High Scores of a player who posts
---@return table scene
local function open_posting_panel(...)
   H.new_game()
   State.identity = {posting = true, letters = "NEK", id = ID}
   Title.enter()
   Network.press(Title, "down", "button", ...)
   return Title
end

---@param name string of the only act that the Attract Mode shows
---@return table scene the whole game, once the act has started
local function show_act(name)
   H.with_patched(Attract, {ACTS = {[name] = Attract.ACTS[name]}}, function()
      Game.start()
      Game.play(20.1)
   end)
   H.equal(State.attract.state, name, "state of the Attract Mode")
   return Game
end

local ATTRACT_KEYS, ATTRACT_TOUCH = {"Press the button"}, {"Tap the screen"}
local CHOOSE_KEYS = {"Left or right: choose   Button: confirm"}
local LETTER_KEYS, LETTER_TOUCH = {"Arrows: choose   Button: next"}, {"Tap the arrows, then OK"}

---@class HintedScreen
---@field open fun(): table scene that shows the hints
---@field keys string[] what it says for keys
---@field touch string[] what it says after a touch

---@type table<string, HintedScreen>
local SCREENS = {
   title = {
      open = function()
         H.new_game()
         Title.enter()
         return Title
      end,
      keys = {"Button: ", "Space", "click", "Press the button to start"},
      touch = {"Tap the screen to start"},
   },
   tutorial = {open = function() return show_act("tutorial") end, keys = ATTRACT_KEYS, touch = ATTRACT_TOUCH},
   demo = {open = function() return show_act("demo") end, keys = ATTRACT_KEYS, touch = ATTRACT_TOUCH},
   results = {
      open = function() return end_run({posting = false}, 0) end,
      keys = {"Up: title   Button: restart"},
      touch = {"Tap here: title", "Tap elsewhere: restart"},
   },
   ["question about posting"] = {
      open = function() return end_run({}, 100) end, keys = CHOOSE_KEYS, touch = {"Tap an answer"},
   },
   ["letters after a run"] = {
      open = function() return end_run({posting = true}, 100) end, keys = LETTER_KEYS, touch = LETTER_TOUCH,
   },
   ["posting menu"] = {open = open_posting_panel, keys = CHOOSE_KEYS, touch = {"Tap a choice"}},
   ["question about stopping"] = {
      open = function() return open_posting_panel("right", "button") end, keys = CHOOSE_KEYS, touch = {"Tap an answer"},
   },
   ["letters in the posting menu"] = {
      open = function() return open_posting_panel("button") end, keys = LETTER_KEYS, touch = LETTER_TOUCH,
   },
}

---@param scene table
---@param shown string[]
---@param hidden string[]
---@param when string
local function assert_hints(scene, shown, hidden, when)
   State.time = 0
   for _, text in ipairs(shown) do assert(H.find_text(scene, text), "no \""..text.."\" "..when) end
   for _, text in ipairs(hidden) do assert(not H.find_text(scene, text), "\""..text.."\" is there "..when) end
end

---@param run fun(screen: HintedScreen, scene: table, name: string)
local function on_each_screen(run)
   Network.with(function()
      for name, screen in pairs(SCREENS) do run(screen, screen.open(), name) end
   end)
end

return {
   ["the hints name keys until a touch, and what to tap from then on"] = function()
      on_each_screen(function(screen, scene, name)
         assert_hints(scene, screen.keys, screen.touch, "before a touch: "..name)
         poll(TOUCH)
         assert_hints(scene, screen.touch, screen.keys, "after a touch: "..name)
      end)
   end,

   ["any other device brings the keys back"] = function()
      on_each_screen(function(screen, scene, name)
         for device, down in pairs(OTHER_DEVICES) do
            poll(TOUCH)
            poll(down)
            assert_hints(scene, screen.keys, screen.touch, "after "..device..": "..name)
         end
      end)
   end,

   ["the mouse press that the engine makes of a touch is no click, for any finger"] = function()
      local screen = SCREENS.title
      local scene = screen.open()
      for finger = 1, input.MAX_TOUCHES do
         poll(OTHER_DEVICES["a click"])
         poll({finger = finger, mouse = true})
         poll({finger = finger, mouse = true, resting = true})
         poll({})
         assert_hints(scene, screen.touch, screen.keys, "after finger "..finger)
      end
   end,

   ["a key pressed while a finger rests on the screen brings the keys back"] = function()
      local screen = SCREENS.title
      local scene = screen.open()
      poll(TOUCH)
      poll({finger = 1, resting = true, key = input.KEY_SPACE})
      poll({finger = 1, resting = true})
      assert_hints(scene, screen.keys, screen.touch, "after a key")
   end,

   ["after a touch, the words on the game over screen lead where they say"] = function()
      for text, scene in pairs({["Tap here: title"] = "title", ["Tap elsewhere: restart"] = "game_play"}) do
         end_run({posting = false}, 0)
         poll(TOUCH)
         Network.tap(GameOver, text)
         H.equal(State.next_scene, scene, text)
      end
   end,

   ["on Android the hints say what to tap from the start, until another device is used"] = function()
      local screen = SCREENS.title
      local scene = screen.open()
      H.with_patched(neko, {PLATFORM = "android"}, function() State.input = Input.new() end)
      assert_hints(scene, screen.touch, screen.keys, "at the start")
      poll({action = input.BTN1})
      assert_hints(scene, screen.keys, screen.touch, "after a gamepad's button")
   end,
}
