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

-- `samples` lists whether the button was down, oldest first, and `pressed` the
-- buttons and keys that went down, since the last game step.
function Input.new()
   return {samples = {}, pressed = {}}
end

-- Called once per rendered frame. A rendered frame can run no game step at all, so
-- what it reads is kept until a step has seen it. The engine itself reads the
-- button once per rendered frame: a press shorter than that never gets here.
---@param state {samples: boolean[], pressed: PressedInputs}
function Input.poll(state)
   local samples = state.samples
   if input.pressed(input.BTN1) or input.key_pressed(input.KEY_SPACE) or input.mouse_pressed(input.MOUSE_LEFT) then
      state.pressed.button = true
      samples[#samples + 1] = true
   end
   if input.mouse_pressed(input.MOUSE_LEFT) then
      local x, y = View.from_screen(input.mouse())
      state.pressed.tap = {x = x, y = y}
   end
   samples[#samples + 1] =
      input.held(input.BTN1) or input.key_held(input.KEY_SPACE) or input.mouse_held(input.MOUSE_LEFT)
   for name, binding in pairs(MENU) do
      if input.pressed(input[binding.action]) or input.key_pressed(input[binding.key]) then
         state.pressed[name] = true
      end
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

function Input.end_step(state)
   state.samples, state.pressed = {}, {}
end

return Input
