local Audio = require("src.audio")
local Config = require("src.config")
local Leaderboard = require("src.leaderboard")
local Online = require("src.online")
local Stars = require("src.stars")
local View = require("src.view")
local Waves = require("src.waves")

local Title = {}

local PLAY, SCORES = 1, 2
local SCORES_Y = 148
local LOCAL_X, ONLINE_X = 8, 112

function Title.enter()
   State.menu = PLAY
   Audio.play_song("title", "intro")
end

---@param dt number
function Title.update(dt)
   Stars.update(State.sky, dt)
   local pressed = State.input.pressed
   local line, wave = State.menu, State.selected_wave
   if pressed.up then State.menu = PLAY end
   if pressed.down then State.menu = SCORES end
   if State.menu == SCORES then Online.want_list(State.online) end
   if pressed.left then State.selected_wave = math.max(State.selected_wave - 1, 1) end
   if pressed.right then State.selected_wave = math.min(State.selected_wave + 1, State.records.max_wave) end
   if State.menu ~= line or State.selected_wave ~= wave then Audio.play("menu_move") end
   if pressed.button and State.menu == PLAY then
      Audio.play("menu_confirm")
      State.next_scene = "game_play"
   end
end

local function draw_menu()
   for i, label in ipairs({"Play: "..Waves.name(State.selected_wave), "High scores"}) do
      local selected = i == State.menu
      View.text_center(
         selected and "> "..label.." <" or label, 60 + i * 18, selected and gfx.COLOR_RED or gfx.COLOR_WHITE
      )
   end
end

local function draw_help()
   local button = input.mapping_for(input.BTN1) or "?"
   View.lines_center({
      "Tap to turn around and fire", "Hold to slow down and charge",
      "Release a full charge to fire big",
   }, 130, gfx.COLOR_WHITE)
   View.parts_center({
      {"Button: ", gfx.COLOR_WHITE}, {button, gfx.COLOR_RED}, {", ", gfx.COLOR_WHITE}, {"Space", gfx.COLOR_RED},
      {" or ", gfx.COLOR_WHITE}, {"click", gfx.COLOR_RED},
   }, 184)
   if View.blink(1) then View.text_center("Press the button to start", 212, gfx.COLOR_RED) end
end

local function draw_scores()
   local entries = State.online.entries
   if entries then
      Leaderboard.draw_column(State.records, LOCAL_X, SCORES_Y)
      Online.draw(entries, ONLINE_X, SCORES_Y)
   else
      Leaderboard.draw(State.records, SCORES_Y)
   end
end

function Title.draw()
   Stars.draw_sky(State.sky)
   View.image_center("logo", 16)
   View.sprite("p", 0, Config.FIELD.center_x - 76, 40)
   View.sprite("p", 0, Config.FIELD.center_x + 76, 40)
   draw_menu()
   View.rect_fill(0, 118, Config.FIELD.width, 2, gfx.COLOR_RED)
   if State.menu == PLAY then draw_help() else draw_scores() end
end

return Title
