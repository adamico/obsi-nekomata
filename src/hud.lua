local Config = require("src.config")
local Input = require("src.input")
local Powerup = require("src.powerup")
local Run = require("src.run")
local View = require("src.view")
local Waves = require("src.waves")

local Hud = {}

-- A line of 12 characters just fits between the screen's edge and the field's frame.
local LEFT_X, RIGHT_X = View.LEFT_PANEL.x + 4, View.RIGHT_PANEL.x + 6
local TOP = 8
local VALUE_OFFSET = 12 -- from a label down to its value
local ENTRY_HEIGHT = 40 -- from one label to the next
local LINE_HEIGHT = 12

local ICON = 16
local HEALTH_SPACING = 20
local POWERUPS_Y = 56
local POWERUP_SPACING = 20
local BAR_X, BAR_WIDTH, BAR_HEIGHT = RIGHT_X + ICON + 4, 48, 6
local NOTICE_Y, NOTICE_LETTERS = 200, 12
local COMBO_Y = 144
local COMBO_BAR_Y, COMBO_BAR_WIDTH = COMBO_Y + 26, ICON + 4 + BAR_WIDTH

-- In the colors of their badges. Each keeps its place, active or not.
local POWERUPS = {
   {kind = "rapid_fire", color = gfx.COLOR_BLUE},
   {kind = "piercing", color = gfx.COLOR_ORANGE},
   {kind = "shield", color = gfx.COLOR_GREEN},
}

local function format_time(seconds)
   seconds = math.floor(seconds)
   return string.format("%02d:%02d", seconds // 60, seconds % 60)
end

local function draw_entry(label, value, x, y)
   View.text(label, x, y, gfx.COLOR_LIGHT_GRAY)
   View.text(tostring(value), x, y + VALUE_OFFSET, gfx.COLOR_WHITE)
end

local function draw_run(game)
   -- before the first wave of a run, `wave` is still the one before it
   local wave = game.state == "run_start" and game.wave + 1 or game.wave
   local entries = {
      {"Score", game.score},
      {"Best", Run.best_score(game)},
      {"Wave", wave},
      {"Cycle", Waves.cycle(wave)},
      {"Time", format_time(game.wave_time)},
   }
   for i, entry in ipairs(entries) do
      draw_entry(entry[1], entry[2], LEFT_X, TOP + (i - 1) * ENTRY_HEIGHT)
   end
end

local function draw_health(game)
   View.text("Health", RIGHT_X, TOP, gfx.COLOR_LIGHT_GRAY)
   for i = 1, Config.PLAYER.health do
      local x, y = RIGHT_X + (i - 1) * HEALTH_SPACING + ICON // 2, TOP + VALUE_OFFSET + 2 + ICON // 2
      if i <= game.player.health then
         View.sprite("health", 0, x, y)
      else
         View.sprite("health", 0, x, y, "silhouette", gfx.COLOR_DARK_GRAY)
      end
   end
end

local function draw_powerups(game)
   View.text("Powerups", RIGHT_X, POWERUPS_Y, gfx.COLOR_LIGHT_GRAY)
   for i, powerup in ipairs(POWERUPS) do
      local left = Powerup.time_left(game, powerup.kind)
      if left > 0 then
         local middle = POWERUPS_Y + VALUE_OFFSET + 2 + ICON // 2 + (i - 1) * POWERUP_SPACING
         local bar_y = middle - BAR_HEIGHT // 2
         View.sprite(powerup.kind, 0, RIGHT_X + ICON // 2, middle)
         View.rect_fill(BAR_X, bar_y, BAR_WIDTH, BAR_HEIGHT, gfx.COLOR_DARK_GRAY)
         -- at least a pixel, for as long as the powerup lasts
         local width = math.ceil(BAR_WIDTH * left / Config.POWERUPS[powerup.kind].duration)
         View.rect_fill(BAR_X, bar_y, width, BAR_HEIGHT, powerup.color)
      end
   end
end

-- The running combo with the time left for its next hit and, for a moment, what the last one paid.
local function draw_combo(game)
   draw_entry("Combo", "x"..game.combo, RIGHT_X, COMBO_Y)
   if game.combo > 0 then
      local width = math.ceil(COMBO_BAR_WIDTH * (game.timers.combo or 0) / Config.SCORE.combo_duration)
      View.rect_fill(RIGHT_X, COMBO_BAR_Y, COMBO_BAR_WIDTH, BAR_HEIGHT, gfx.COLOR_DARK_GRAY)
      View.rect_fill(RIGHT_X, COMBO_BAR_Y, width, BAR_HEIGHT, gfx.COLOR_YELLOW)
   end
   local ended = game.last_combo
   if not ended then return end
   local lines = {ended.record and "New record!" or "Combo over", "x"..ended.count, "+"..ended.bonus}
   for i, line in ipairs(lines) do
      View.text(
         line, RIGHT_X, COMBO_Y + ENTRY_HEIGHT + (i - 1) * LINE_HEIGHT,
         ended.record and gfx.COLOR_YELLOW or gfx.COLOR_LIGHT_GRAY
      )
   end
end

---@param name string
---@return string[] lines that fit the panel
local function wrap(name)
   local lines = {""}
   for word in name:gmatch("%S+") do
      local line = lines[#lines]
      local longer = line == "" and word or line.." "..word
      if #longer > NOTICE_LETTERS then
         lines[#lines + 1] = word
      else
         lines[#lines] = longer
      end
   end
   return lines
end

---@param notice AchievementNotice
local function draw_notice(notice)
   View.medal(LEFT_X + ICON // 2, NOTICE_Y + View.FONT_HEIGHT // 2, true)
   View.text("Unlocked", LEFT_X + ICON + 2, NOTICE_Y, gfx.COLOR_WHITE)
   for i, line in ipairs(wrap(notice.name)) do
      View.text(line, LEFT_X, NOTICE_Y + i * LINE_HEIGHT, gfx.COLOR_YELLOW)
   end
end

-- How long the wave took and what that paid, in lines for View.lines_middle.
local function wave_result(game)
   local bonus = {{"Bonus: "..game.wave_bonus, gfx.COLOR_GREEN}}
   if game.bonus_mult > 1 then bonus[2] = {" x"..game.bonus_mult.."!", gfx.COLOR_RED} end
   return {{{"Time: "..format_time(game.wave_time), gfx.COLOR_WHITE}}, bonus}
end

local function next_wave(game)
   return {{"Prepare for "..Waves.name(game.wave + 1), gfx.COLOR_WHITE}}
end

-- The message over the field in each state of the wave machine that has one.
local MESSAGES = {
   run_start = function(game)
      View.lines_middle({{{"Game start!", gfx.COLOR_RED}}, next_wave(game)})
   end,
   transition = function(game)
      View.lines_middle({{{"Wave "..game.wave.." cleared!", gfx.COLOR_RED}}, next_wave(game)}, wave_result(game))
   end,
   boss_defeated = function(game)
      View.lines_middle({
         {{"Boss defeated!", gfx.COLOR_RED}},
         {{"Do you want more?", gfx.COLOR_WHITE}},
         {{"Prepare for cycle "..Waves.cycle(game.wave + 1), gfx.COLOR_WHITE}},
      }, wave_result(game))
   end,
}

-- Run information goes in the panels; only wave messages are drawn over the field.
function Hud.draw(game)
   draw_run(game)
   draw_health(game)
   draw_powerups(game)
   draw_combo(game)
   if game.notice then draw_notice(game.notice) end
   local draw_message = MESSAGES[game.state]
   if draw_message then draw_message(game) end
end

---Blinks over the field what starts a Run.
---@param y integer
function Hud.draw_press_prompt(y)
   if View.blink(1) then
      View.text_center(Input.hint(State.input, "Press the button", "Tap the screen"), y, gfx.COLOR_RED)
   end
end

return Hud
