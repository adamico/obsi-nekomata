-- The one button, plus the few menu keys the title and game over screens need.
local View = require("src.view")

local Input = {}

local MENU = {
   up = {action = "UP", key = "KEY_UP"},
   down = {action = "DOWN", key = "KEY_DOWN"},
   left = {action = "LEFT", key = "KEY_LEFT"},
   right = {action = "RIGHT", key = "KEY_RIGHT"},
}

---@class PressedInputs what went down since the last game step
---@field button boolean? the one button, a tap or click anywhere included
---@field tap {x: number, y: number}? where the last tap or click was, in field coordinates
---@field up boolean?
---@field down boolean?
---@field left boolean?
---@field right boolean?

---@class InputState
---@field samples boolean[]
---@field pressed PressedInputs
---@field by_touch boolean whether the last input came from a finger. True on Android before any input

-- `samples` lists whether the button was down, oldest first, and `pressed` the
-- buttons and keys that went down, since the last game step.
---@return InputState
function Input.new()
   return {samples = {}, pressed = {}, by_touch = neko.PLATFORM == "android"}
end

---@return boolean present whether a finger is on the screen, or was lifted in this frame
---@return boolean landed whether one went down in this frame
local function read_fingers()
   local present, landed = false, false
   for i = 1, input.MAX_TOUCHES do
      present = present or input.touch(i) ~= nil
      landed = landed or input.touch_pressed(i)
   end
   return present, landed
end

-- Called once per rendered frame. A rendered frame can run no game step at all, so
-- what it reads is kept until a step has seen it. The engine itself reads the
-- button once per rendered frame: a press shorter than that never gets here.
---@param state InputState
function Input.poll(state)
   local samples = state.samples
   local finger_present, finger_landed = read_fingers()
   local clicked = input.mouse_pressed(input.MOUSE_LEFT)
   local key_or_pad = input.pressed(input.BTN1) or input.key_pressed(input.KEY_SPACE)
   if key_or_pad or clicked then
      state.pressed.button = true
      samples[#samples + 1] = true
   end
   if clicked then
      local x, y = View.from_screen(input.mouse())
      state.pressed.tap = {x = x, y = y}
   end
   samples[#samples + 1] =
      input.held(input.BTN1) or input.key_held(input.KEY_SPACE) or input.mouse_held(input.MOUSE_LEFT)
   for name, binding in pairs(MENU) do
      if input.pressed(input[binding.action]) or input.key_pressed(input[binding.key]) then
         state.pressed[name] = true
         key_or_pad = true
      end
   end
   if finger_landed or clicked and finger_present then
      state.by_touch = true
   elseif key_or_pad or clicked then
      state.by_touch = false
   end
end

---@param pressed PressedInputs
---@param area Area
---@return boolean whether there was a tap or click in the area
function Input.tapped(pressed, area)
   local tap = pressed.tap
   return tap ~= nil and util.point_in_rect(tap, area)
end

---@param pressed PressedInputs
---@return boolean whether the button or any menu key went down
function Input.any(pressed)
   return next(pressed) ~= nil
end

---@param state InputState
---@param for_keys string
---@param for_touch string
---@return string hint that fits the last input
function Input.hint(state, for_keys, for_touch)
   return state.by_touch and for_touch or for_keys
end

---@param state InputState
function Input.end_step(state)
   state.samples, state.pressed = {}, {}
end

return Input
