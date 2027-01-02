local Achievements = require("src.achievements")
local Attract = require("src.attract")
local Audio = require("src.audio")
local Config = require("src.config")
local Input = require("src.input")
local Leaderboard = require("src.leaderboard")
local Online = require("src.online")
local PostingPanel = require("src.posting_panel")
local SecretCode = require("src.secret_code")
local Stars = require("src.stars")
local View = require("src.view")
local Waves = require("src.waves")

local Title = {}

local PLAY, SCORES, ACHIEVEMENTS = 1, 2, 3
local SCORES_Y = 142
local MENU_Y, MENU_STEP = 67, 17
local MENU_AREAS = {
   {x = 0, y = 62, w = 320, h = 20}, {x = 0, y = 82, w = 320, h = 17}, {x = 0, y = 99, w = 320, h = 19},
}
local LOCAL_X, ONLINE_X = 8, 112
local VERSION_TEXT = "v"..Config.VERSION
local VERSION_MARGIN = 4

function Title.enter()
   State.menu = PLAY
   State.posting_panel = nil
   State.secret_code = SecretCode.new()
   Attract.count_down(State.attract)
   Audio.play_song("title", "intro")
end

---@param pressed PressedInputs
---@return boolean opened
local function open_boss_message(pressed)
   local wave = SecretCode.read(State.secret_code, pressed, State.menu == SCORES, State.selected_wave)
   if not wave then return false end
   State.selected_wave = wave
   State.next_scene = "boss_message"
   return true
end

---@param pressed PressedInputs
local function update_menu(pressed)
   local line, wave = State.menu, State.selected_wave
   local tapped_line
   for i, area in ipairs(MENU_AREAS) do
      if Input.tapped(pressed, area) and i ~= line then tapped_line = i end
   end
   if tapped_line then State.menu = tapped_line end
   if pressed.up then State.menu = math.max(State.menu - 1, PLAY) end
   if pressed.down then State.menu = math.min(State.menu + 1, ACHIEVEMENTS) end
   if pressed.left then State.selected_wave = math.max(State.selected_wave - 1, 1) end
   if pressed.right then State.selected_wave = math.min(State.selected_wave + 1, State.records.max_wave) end
   if State.menu ~= line or State.selected_wave ~= wave then Audio.play("menu_move") end
   if pressed.button and State.menu == PLAY and not tapped_line then
      Audio.play("menu_confirm")
      State.next_scene = "game_play"
   end
   if pressed.button and State.menu == ACHIEVEMENTS then
      Audio.play("menu_confirm")
      State.next_scene = "achievements"
   end
   if line == SCORES and State.menu == SCORES then State.posting_panel = PostingPanel.open(pressed) end
end

---@param dt number
function Title.update(dt)
   Stars.update(State.sky, dt)
   local pressed = State.input.pressed
   if not State.posting_panel then
      if open_boss_message(pressed) then return end
      update_menu(pressed)
      if State.posting_panel then State.secret_code = SecretCode.new() end
   elseif not PostingPanel.update(State.posting_panel, pressed) then
      State.posting_panel = nil
   end
   Attract.wait(State.attract, dt, State.posting_panel ~= nil)
   Online.retry_change(State.online)
   if State.menu == SCORES then Online.want_list(State.online, State.identity) end
end

---@param line integer the selected one
local function draw_menu(line)
   for i, label in ipairs({"Play: "..Waves.name(State.selected_wave), "High scores", "Achievements"}) do
      local selected = i == line
      View.text_center(
         selected and "> "..label.." <" or label, MENU_Y + (i - 1) * MENU_STEP,
         selected and gfx.COLOR_RED or gfx.COLOR_WHITE
      )
   end
end

local function draw_keys()
   local button = input.mapping_for(input.BTN1) or "?"
   View.parts_center({
      {"Button: ", gfx.COLOR_WHITE}, {button, gfx.COLOR_RED}, {", ", gfx.COLOR_WHITE}, {"Space", gfx.COLOR_RED},
      {" or ", gfx.COLOR_WHITE}, {"click", gfx.COLOR_RED},
   }, 184)
end

local function draw_help()
   View.lines_center({
      "Tap to turn around and fire", "Hold to slow down and charge",
      "Release a full charge to fire big",
   }, 130, gfx.COLOR_WHITE)
   if not State.input.by_touch then draw_keys() end
   if View.blink(1) then
      View.text_center(
         Input.hint(State.input, "Press the button to start", "Tap the screen to start"), 212, gfx.COLOR_RED
      )
   end
end

local function draw_scores()
   local list = State.online.list
   if list then
      Leaderboard.draw_column(State.records, LOCAL_X, SCORES_Y)
      Online.draw(list, ONLINE_X, SCORES_Y)
   else
      Leaderboard.draw(State.records, SCORES_Y)
   end
end

local function draw_achievements()
   View.text_center(Achievements.count_unlocked().." of "..#Config.ACHIEVEMENTS.." unlocked", 150, gfx.COLOR_WHITE)
   View.text_center(
      Input.hint(State.input, "Press the button to see them", "Tap the screen to see them"), 174, gfx.COLOR_RED
   )
end

local function draw_version()
   local screen = View.SCREEN
   View.text(
      VERSION_TEXT, screen.x + screen.w - View.text_width(VERSION_TEXT) - VERSION_MARGIN,
      screen.y + screen.h - View.FONT_HEIGHT - VERSION_MARGIN, gfx.COLOR_LIGHT_GRAY
   )
end

---@param line integer the selected one
local function draw_top(line)
   Stars.draw_sky(State.sky)
   View.image_center("logo", 16)
   for _, place in pairs(Config.TITLE_SHOOTERS) do View.sprite("p", 0, place.x, place.y) end
   draw_menu(line)
   View.rect_fill(0, 118, Config.FIELD.width, 2, gfx.COLOR_RED)
   draw_version()
end

function Title.draw()
   draw_top(State.menu)
   if State.menu == PLAY then
      draw_help()
   elseif State.menu == ACHIEVEMENTS then
      draw_achievements()
   elseif State.posting_panel then
      PostingPanel.draw(State.posting_panel)
   else
      PostingPanel.draw_button()
      draw_scores()
   end
end

---Draws the title with "High scores" selected, and nothing to press.
function Title.draw_high_scores()
   draw_top(SCORES)
   draw_scores()
end

return Title
