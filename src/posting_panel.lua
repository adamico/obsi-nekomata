local Audio = require("src.audio")
local Config = require("src.config")
local Fsm = require("src.fsm")
local Identity = require("src.identity")
local Input = require("src.input")
local LetterPicker = require("src.letter_picker")
local Online = require("src.online")
local Question = require("src.question")
local View = require("src.view")

local PostingPanel = {}

local MENU_Y, HINT_Y = 136, 212
local OPEN_AREA = {x = 8, y = 220, w = 96, h = 20}
local WIDTH, STEP = 96, 104
local FIRST_X = Config.FIELD.center_x - STEP - WIDTH // 2

---@class PostingPanel what the player changes about posting, in place of the high scores
---@field state "opening"|"menu"|"starting"|"stopping"|"picking"|"closed"
---@field choice integer the marked choice of the menu
---@field question Question? while starting or stopping
---@field picker LetterPicker? while picking

---@type {label: string, event: string, area: Area}[]
local CHOICES = {
   {label = "Letters", event = "pick"},
   {label = "Stop posting", event = "stop"},
   {label = "Back", event = "close"},
}
for i, choice in ipairs(CHOICES) do choice.area = {x = FIRST_X + (i - 1) * STEP, y = 172, w = WIDTH, h = 26} end

local TRANSITIONS = "choose:opening>menu,start:opening>starting,stop:menu>stopping,"
   .."pick:menu|starting>picking,close:*>closed"

local machine = Fsm.new(TRANSITIONS, {
   starting = function(panel) panel.question = Question.about_posting() end,
   stopping = function(panel)
      panel.question = Question.new({
         "Stop posting your scores?", "Your entry in the online list goes away",
         "as soon as the server can be reached.",
      })
   end,
   picking = function(panel) panel.picker = LetterPicker.new(State.identity) end,
})

---@param pressed PressedInputs
---@return PostingPanel? panel nil when the player doesn't open it
function PostingPanel.open(pressed)
   if not pressed.button or pressed.tap and not Input.tapped(pressed, OPEN_AREA) then return nil end
   Audio.play("menu_confirm")
   local panel = {state = "opening", choice = 1}
   machine:send(panel, State.identity.posting and "choose" or "start")
   return panel
end

---@param panel PostingPanel
---@param pressed PressedInputs
local function update_menu(panel, pressed)
   local chosen = pressed.button and not pressed.tap and CHOICES[panel.choice]
   for _, choice in ipairs(CHOICES) do
      if Input.tapped(pressed, choice.area) then chosen = choice end
   end
   if chosen then
      Audio.play("menu_confirm")
      machine:send(panel, chosen.event)
      return
   end
   local change = pressed.left and -1 or pressed.right and 1 or 0
   local choice = util.clamp(panel.choice + change, 1, #CHOICES)
   if choice ~= panel.choice then
      panel.choice = choice
      Audio.play("menu_move")
   end
end

---@type table<string, fun(panel: PostingPanel, pressed: PressedInputs)> by the panel's state
local UPDATES = {
   menu = update_menu,
   starting = function(panel, pressed)
      local answer = Question.update(panel.question, pressed)
      if answer == nil then return end
      if answer then Identity.answer(State.identity, true) end
      machine:send(panel, answer and not Identity.can_post(State.identity) and "pick" or "close")
   end,
   stopping = function(panel, pressed)
      local answer = Question.update(panel.question, pressed)
      if answer == nil then return end
      if answer then Online.stop_posting(State.online) end
      machine:send(panel, "close")
   end,
   picking = function(panel, pressed)
      local letters = LetterPicker.update(panel.picker, pressed)
      if not letters then return end
      Identity.sign(State.identity, letters)
      Online.send_change(State.online)
      machine:send(panel, "close")
   end,
}

---@param panel PostingPanel
---@param pressed PressedInputs
---@return boolean open false once the player is done
function PostingPanel.update(panel, pressed)
   UPDATES[panel.state](panel, pressed)
   return panel.state ~= "closed"
end

---Draws the button that opens the panel, under the high scores.
function PostingPanel.draw_button()
   local identity = State.identity
   local label = "Posting: "..(identity.posting and (identity.letters or "on") or "off")
   if identity.posting and Identity.has_refused_letters(identity) then label = identity.letters.." is refused" end
   View.button(label, OPEN_AREA, true)
end

---@param identity Identity
---@return string
local function menu_text(identity)
   if Identity.can_post(identity) then return "Your scores are posted as "..identity.letters.."." end
   if identity.letters then return "The server refuses "..identity.letters..". Pick other letters." end
   return "Pick letters to post your scores."
end

---@type table<string, fun(panel: PostingPanel)> by the panel's state
local DRAWINGS = {
   menu = function(panel)
      View.text_center(menu_text(State.identity), MENU_Y, gfx.COLOR_WHITE)
      for i, choice in ipairs(CHOICES) do View.button(choice.label, choice.area, i == panel.choice) end
      View.text_center(
         Input.hint(State.input, "Left or right: choose   Button: confirm", "Tap a choice"), HINT_Y, gfx.COLOR_WHITE
      )
   end,
   picking = function(panel) LetterPicker.draw(panel.picker, true) end,
}

---@param panel PostingPanel
local function draw_question(panel)
   Question.draw(panel.question, true)
end
DRAWINGS.starting, DRAWINGS.stopping = draw_question, draw_question

---@param panel PostingPanel
function PostingPanel.draw(panel)
   DRAWINGS[panel.state](panel)
end

return PostingPanel
