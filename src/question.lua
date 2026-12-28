local Audio = require("src.audio")
local Config = require("src.config")
local Input = require("src.input")
local View = require("src.view")

local Question = {}

local LINES_Y = 120
local CENTER_X = Config.FIELD.center_x
local YES = {x = CENTER_X - 76, y = 176, w = 64, h = 26}
local NO = {x = CENTER_X + 12, y = 176, w = 64, h = 26}

---@class Question a question with the answers yes and no, in the lower half of the field
---@field lines string[]
---@field choice "left"|"right"|nil the marked answer, nil until an arrow marks one

---@param lines string[] three at most
---@return Question
function Question.new(lines)
   return {lines = lines}
end

---@return Question question that a player must say yes to before any score is sent
function Question.about_posting()
   return Question.new({
      "Post your scores online?", "Everyone can see your best score", "and the three letters you pick.",
   })
end

---@param question Question
---@param pressed PressedInputs
---@return boolean? answer nil while there is none
function Question.update(question, pressed)
   local answer
   if pressed.tap then
      if Input.tapped(pressed, YES) then answer = true elseif Input.tapped(pressed, NO) then answer = false end
   elseif pressed.button and question.choice then
      answer = question.choice == "left"
   end
   if answer ~= nil then
      Audio.play("menu_confirm")
      return answer
   end
   local choice = pressed.left and "left" or pressed.right and "right"
   if choice and choice ~= question.choice then
      question.choice = choice
      Audio.play("menu_move")
   end
end

---@param question Question
---@param ready boolean whether it takes an answer yet
function Question.draw(question, ready)
   View.lines_center(question.lines, LINES_Y, gfx.COLOR_WHITE)
   View.button("Yes", YES, question.choice == "left")
   View.button("No", NO, question.choice == "right")
   if ready then
      View.text_center(
         Input.hint(State.input, "Left or right: choose   Button: confirm", "Tap an answer"), 212, gfx.COLOR_WHITE
      )
   end
end

return Question
