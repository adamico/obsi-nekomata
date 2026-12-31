local Config = require("src.config")
local Input = require("src.input")

local SecretCode = {}

local CODES, SHOOTERS, TAP_SIZE = Config.SECRET_CODES, Config.TITLE_SHOOTERS, Config.SHOOTER_TAP_SIZE
local ARROWS = {"up", "down", "left", "right"}
local LONGEST = 0
for _, code in ipairs(CODES) do LONGEST = math.max(LONGEST, #code) end

---@alias SecretCodeSign "up"|"down"|"left"|"right"|"button"|"left_shooter"|"right_shooter"|"elsewhere"

---@class SecretCodeEntry
---@field sign SecretCodeSign
---@field wave integer the Wave that was chosen before it

---@class SecretCode what was pressed on the title, as far as it can matter
---@field entries SecretCodeEntry[] oldest first

---@return SecretCode
function SecretCode.new()
   return {entries = {}}
end

---@param place {x: number, y: number}
---@return Area
local function tap_area(place)
   return {x = place.x - TAP_SIZE / 2, y = place.y - TAP_SIZE / 2, w = TAP_SIZE, h = TAP_SIZE}
end

---@param pressed PressedInputs
---@param scores_selected boolean
---@return SecretCodeSign
local function sign_of_tap(pressed, scores_selected)
   if scores_selected then
      if Input.tapped(pressed, tap_area(SHOOTERS.left)) then return "left_shooter" end
      if Input.tapped(pressed, tap_area(SHOOTERS.right)) then return "right_shooter" end
   end
   return "elsewhere"
end

---@param pressed PressedInputs
---@param scores_selected boolean
---@return SecretCodeSign[]
local function signs_of(pressed, scores_selected)
   local signs = {}
   for _, name in ipairs(ARROWS) do
      if pressed[name] then signs[#signs + 1] = name end
   end
   if pressed.tap then
      signs[#signs + 1] = sign_of_tap(pressed, scores_selected)
   elseif pressed.button then
      signs[#signs + 1] = "button"
   end
   return signs
end

---@param entries SecretCodeEntry[]
---@param code SecretCodeSign[]
---@return integer? first the entry that the code begins with, nil when the entries don't end with it
local function find_code(entries, code)
   local before = #entries - #code
   if before < 0 then return nil end
   for i, sign in ipairs(code) do
      if entries[before + i].sign ~= sign then return nil end
   end
   return before + 1
end

---Call it in every step of the title, before the menu takes what was pressed.
---@param secret_code SecretCode
---@param pressed PressedInputs
---@param scores_selected boolean whether the menu is on the High Scores
---@param wave integer the chosen one
---@return integer? wave the one that was chosen before the code, once the code is complete
function SecretCode.read(secret_code, pressed, scores_selected, wave)
   local entries = secret_code.entries
   for _, sign in ipairs(signs_of(pressed, scores_selected)) do
      entries[#entries + 1] = {sign = sign, wave = wave}
      if #entries > LONGEST then table.remove(entries, 1) end
      for _, code in ipairs(CODES) do
         local first = find_code(entries, code)
         if first then return entries[first].wave end
      end
   end
end

return SecretCode
