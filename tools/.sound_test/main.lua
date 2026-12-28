local Page = require("page")

local COLUMNS = 2
local MARGIN, GAP = 8, 4
local BUTTON_WIDTH, BUTTON_HEIGHT = 128, 26
local TITLE_HEIGHT = BUTTON_HEIGHT + GAP
local WIDTH, MIN_HEIGHT = 2 * MARGIN + COLUMNS * BUTTON_WIDTH + (COLUMNS - 1) * GAP, 360
local STOP = {label = "stop", x = WIDTH - MARGIN - BUTTON_WIDTH, y = MARGIN, color = gfx.COLOR_RED}
local TITLES = {song = "SONGS AND JINGLES", sound = "SOUND EFFECTS"}
local COLORS = {song = gfx.COLOR_DARK_PURPLE, sound = gfx.COLOR_DARK_GREEN}

---@class SoundTestPlace
---@field button SoundTestButton
---@field label string
---@field color integer
---@field x number
---@field y number

---@class SoundTestLayout
---@field titles {text: string, y: number}[]
---@field buttons SoundTestPlace[]
---@field height number that the page needs

---@class SoundTestState: AudioState
---@field time number seconds since the start
---@field page SoundTestPage
---@field layout SoundTestLayout

---@param page SoundTestPage
---@return SoundTestLayout
local function lay_out(page)
   local layout = {titles = {}, buttons = {}}
   local y, column, kind = MARGIN, 0, nil
   for _, button in ipairs(page.buttons) do
      if button.kind ~= kind then
         if kind then y = y + BUTTON_HEIGHT + 2 * GAP end
         kind, column = button.kind, 0
         layout.titles[#layout.titles + 1] = {text = TITLES[kind], y = y}
         y = y + TITLE_HEIGHT
      elseif column == COLUMNS then
         y, column = y + BUTTON_HEIGHT + GAP, 0
      end
      layout.buttons[#layout.buttons + 1] = {
         button = button, label = button.label, color = COLORS[kind],
         x = MARGIN + column * (BUTTON_WIDTH + GAP), y = y,
      }
      column = column + 1
   end
   layout.height = y + BUTTON_HEIGHT + MARGIN
   return layout
end

---@return SoundTestPage
local function new_page()
   return Page.new(neko.read_json("catalog.json"))
end

---@param place table
---@return boolean
local function is_pointed_at(place)
   return input.mouse_over(place.x, place.y, BUTTON_WIDTH, BUTTON_HEIGHT)
end

---@param place table
---@param is_lit boolean
local function draw_button(place, is_lit)
   local fill = is_lit and gfx.COLOR_ORANGE or place.color
   gfx.rect_fill(place.x, place.y, BUTTON_WIDTH, BUTTON_HEIGHT, fill)
   if is_pointed_at(place) then gfx.rect(place.x, place.y, BUTTON_WIDTH, BUTTON_HEIGHT, gfx.COLOR_WHITE) end
   gfx.text(place.label, place.x + 6, place.y + 7, is_lit and gfx.COLOR_BLACK or gfx.COLOR_WHITE)
end

function _config()
   return {
      name = "OBSI sound test",
      game_id = "com.kc00l.obsi.sound_test",
      game_width = WIDTH,
      game_height = math.max(MIN_HEIGHT, lay_out(new_page()).height),
   }
end

function _init()
   local page = new_page()
   ---@type SoundTestState
   State = {time = 0, page = page, layout = lay_out(page)}
end

function _update(dt)
   if input.mouse_pressed(input.MOUSE_LEFT) then
      if is_pointed_at(STOP) then Page.stop(State.page) end
      for _, place in ipairs(State.layout.buttons) do
         if is_pointed_at(place) then Page.press(State.page, place.button) end
      end
   end
   Page.update(State.page, dt)
end

function _draw()
   gfx.clear(gfx.COLOR_BLACK)
   for _, title in ipairs(State.layout.titles) do gfx.text(title.text, MARGIN, title.y + 7, gfx.COLOR_LIGHT_GRAY) end
   for _, place in ipairs(State.layout.buttons) do
      draw_button(place, Page.is_playing(State.page, place.button))
   end
   draw_button(STOP, false)
end
