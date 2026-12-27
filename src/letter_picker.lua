local Audio = require("src.audio")
local Input = require("src.input")
local View = require("src.view")

local LetterPicker = {}

local FIRST, LAST = ("A"):byte(), ("Z"):byte()
local COUNT = 3
local OK = COUNT + 1
local TITLE_Y, UP_Y, LETTER_Y, DOWN_Y = 120, 138, 162, 186
local COLUMN_X, COLUMN_STEP, COLUMN_WIDTH, ROW_HEIGHT = 72, 40, 36, 22
local OK_AREA = {x = 204, y = LETTER_Y - 2, w = 48, h = 26}

---@class LetterPicker three letters and an OK button, in the lower half of the field
---@field letters integer[] as character codes
---@field title string
---@field place integer what the arrows and the button work on: a letter from 1 to 3, or 4 for OK

---@param letters string? the letters to start with
---@param refused boolean? whether the server refused those letters
---@return LetterPicker
function LetterPicker.new(letters, refused)
   return {
      letters = {(letters or "AAA"):byte(1, COUNT)}, place = 1,
      title = refused and "Those letters are refused. Pick others" or "Sign with three letters",
   }
end

---@param place integer
---@param y number
---@return Area
local function area(place, y)
   return {x = COLUMN_X + (place - 1) * COLUMN_STEP, y = y, w = COLUMN_WIDTH, h = ROW_HEIGHT}
end

---@param picker LetterPicker
---@param place integer
---@param change integer
local function turn(picker, place, change)
   picker.place = place
   if place ~= OK then picker.letters[place] = util.wrap(picker.letters[place] + change, FIRST, LAST + 1) end
end

---@param picker LetterPicker
---@param pressed PressedInputs
---@return boolean confirmed
local function take_tap(picker, pressed)
   for place = 1, COUNT do
      if Input.tapped(pressed, area(place, UP_Y)) then turn(picker, place, 1) end
      if Input.tapped(pressed, area(place, LETTER_Y)) then turn(picker, place, 0) end
      if Input.tapped(pressed, area(place, DOWN_Y)) then turn(picker, place, -1) end
   end
   return Input.tapped(pressed, OK_AREA)
end

---@param picker LetterPicker
---@param pressed PressedInputs
---@return boolean confirmed
local function take_keys(picker, pressed)
   if pressed.up then turn(picker, picker.place, 1) end
   if pressed.down then turn(picker, picker.place, -1) end
   if pressed.left then picker.place = math.max(picker.place - 1, 1) end
   if pressed.right then picker.place = math.min(picker.place + 1, OK) end
   if not pressed.button then return false end
   if picker.place == OK then return true end
   picker.place += 1
   return false
end

---@param picker LetterPicker
---@param pressed PressedInputs
---@return string? letters once the player confirms them
function LetterPicker.update(picker, pressed)
   local place, letters = picker.place, string.char(table.unpack(picker.letters))
   if (pressed.tap and take_tap or take_keys)(picker, pressed) then
      Audio.play("menu_confirm")
      return letters
   end
   if picker.place ~= place or string.char(table.unpack(picker.letters)) ~= letters then Audio.play("menu_move") end
end

---@param picker LetterPicker
---@param ready boolean whether it takes the button yet
function LetterPicker.draw(picker, ready)
   View.text_center(picker.title, TITLE_Y, gfx.COLOR_YELLOW)
   for place, letter in ipairs(picker.letters) do
      local color = place == picker.place and gfx.COLOR_RED or gfx.COLOR_WHITE
      View.triangle(area(place, UP_Y), "up", color)
      View.text_middle(string.char(letter), area(place, LETTER_Y), color, 2)
      View.triangle(area(place, DOWN_Y), "down", color)
   end
   View.button("OK", OK_AREA, picker.place == OK)
   if ready then View.text_center("Arrows: choose   Button: next", 212, gfx.COLOR_WHITE) end
end

return LetterPicker
