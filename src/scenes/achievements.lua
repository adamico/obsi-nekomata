local Achievements = require("src.achievements")
local Audio = require("src.audio")
local Config = require("src.config")
local Input = require("src.input")
local Stars = require("src.stars")
local View = require("src.view")

local AchievementsScene = {}

local TITLE_Y, FIRST_Y, ROW_STEP, HINT_Y = 5, 24, 20, 226
local MEDAL_X = View.SCREEN.x + 24
local NAME_X, RULE_X = MEDAL_X + 16, MEDAL_X + 126
local SECRET = "???"
local KEYS = {"button", "up", "down", "left", "right"}

function AchievementsScene.enter() end

---@param dt number
function AchievementsScene.update(dt)
   Stars.update(State.sky, dt)
   for _, key in ipairs(KEYS) do
      if State.input.pressed[key] then State.next_scene = "title" end
   end
   if State.next_scene then Audio.play("menu_confirm") end
end

---@param entry AchievementConfig
---@return string
local function rule_text(entry)
   if not entry.goal then return entry.rule end
   return entry.rule.." ("..Achievements.progress(entry.id).." / "..entry.goal..")"
end

---@param entry AchievementConfig
---@param y number of its texts
local function draw_row(entry, y)
   local unlocked = Achievements.is_unlocked(entry.id)
   local is_hidden = entry.secret and not unlocked
   View.medal(MEDAL_X, y + View.FONT_HEIGHT // 2, unlocked)
   View.text(is_hidden and SECRET or entry.name, NAME_X, y, unlocked and gfx.COLOR_YELLOW or gfx.COLOR_WHITE)
   View.text(is_hidden and SECRET or rule_text(entry), RULE_X, y, gfx.COLOR_LIGHT_GRAY)
end

function AchievementsScene.draw()
   Stars.draw_sky(State.sky)
   View.text_center(
      "Achievements: "..Achievements.count_unlocked().." of "..#Config.ACHIEVEMENTS, TITLE_Y, gfx.COLOR_RED
   )
   for i, entry in ipairs(Config.ACHIEVEMENTS) do draw_row(entry, FIRST_Y + (i - 1) * ROW_STEP) end
   View.text_center(Input.hint(State.input, "Button: title", "Tap the screen: title"), HINT_Y, gfx.COLOR_WHITE)
end

return AchievementsScene
