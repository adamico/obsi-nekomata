local Audio = require("src.audio")
local Config = require("src.config")
local Fsm = require("src.fsm")
local Input = require("src.input")
local Stars = require("src.stars")
local Timers = require("src.timers")
local View = require("src.view")

local BossMessage = {}

local MESSAGE, FIELD = Config.BOSS_MESSAGE, Config.FIELD
local TEXT_SCALE = 2
local SCANLINE_GAP = 3
local LONGEST_DASH, DASH_HEIGHT = 60, 2

---@class BossMessage
---@field state "arriving"|"static"|"speaking"|"holding"|"over"
---@field timers {left: number?} seconds until the state ends
---@field time number seconds since it began
---@field sound integer? the voice of the static or the Boss, while it plays

local machine = Fsm.new(
   "begin:arriving>static,go_on:static>speaking,go_on:speaking>holding,go_on:holding>over,skip:*>over",
   {
      static = function(message)
         message.timers.left = MESSAGE.static_duration
         message.sound = Audio.play("static")
      end,
      speaking = function(message)
         message.timers.left = MESSAGE.voice_duration
         message.sound = Audio.play("boss_voice")
      end,
      holding = function(message)
         message.timers.left = MESSAGE.hold_duration
         message.sound = nil
      end,
      over = function(message)
         Audio.stop(message.sound)
         message.sound = nil
         State.next_scene = "title"
      end,
   }
)

function BossMessage.enter()
   Audio.stop_music()
   State.boss_message = {state = "arriving", timers = {}, time = 0}
   machine:send(State.boss_message, "begin")
end

---@param dt number
function BossMessage.update(dt)
   local message = assert(State.boss_message)
   Stars.update(State.sky, dt)
   message.time += dt
   if Input.any(State.input.pressed) then
      machine:send(message, "skip")
   else
      Timers.update(message, dt, function() machine:send(message, "go_on") end)
   end
end

---@param message BossMessage
---@return number seconds since the Boss began to speak, at most the length of the voice
local function voice_time(message)
   if message.state == "speaking" then return MESSAGE.voice_duration - message.timers.left end
   return MESSAGE.voice_duration
end

---@param seed number
---@return number from 0 to 1, always the same for the same seed
local function noise(seed)
   return math.sin(seed * 12.9898) * 43758.5453 % 1
end

---@param time number seconds of the voice
---@return number loudness from 0 to 1
local function loudness(time)
   local breath = MESSAGE.breath
   if time >= breath.from and time < breath.to then
      return 0.3 * math.sin(math.pi * (time - breath.from) / (breath.to - breath.from))
   end
   local loudest = 0
   for _, line in ipairs(MESSAGE.phrase) do
      for _, word in ipairs(line) do
         if time >= word.at then loudest = math.max(loudest, 1 - (time - word.at) / MESSAGE.glow_fade) end
      end
   end
   return loudest
end

---@param message BossMessage
---@param picture integer the number of the flickering picture
local function draw_boss(message, picture)
   local boss, glow, flicker = MESSAGE.boss, MESSAGE.glow, MESSAGE.flicker
   local x = FIELD.center_x + (picture % flicker.slip_every == 0 and 2 or 0)
   View.large_sprite("B", 0, x, boss.y, boss.scale, util.lerp(flicker.lowest_alpha, 1, noise(picture)))
   local level = loudness(voice_time(message))
   View.glow(
      x, boss.y, util.lerp(glow.first_radius, glow.last_radius, level), gfx.COLOR_YELLOW,
      util.lerp(glow.first_alpha, glow.last_alpha, level)
   )
end

---@param line SpokenWord[]
---@param time number seconds of the voice
---@return string text with a space for each letter that is still to come
local function typed(line, time)
   local words = {}
   for i, word in ipairs(line) do
      local letters = util.clamp((time - word.at) * MESSAGE.typing_speed // 1 + 1, 0, #word.text)
      if time < word.at then letters = 0 end
      words[i] = word.text:sub(1, letters)..(" "):rep(#word.text - letters)
   end
   return table.concat(words, " ")
end

---@param time number seconds of the voice
local function draw_phrase(time)
   for i, line in ipairs(MESSAGE.phrase) do
      View.text_center(typed(line, time), MESSAGE.text_y + (i - 1) * MESSAGE.line_height, gfx.COLOR_RED, TEXT_SCALE)
   end
end

---@param picture integer
---@param alpha number
local function draw_noise(picture, alpha)
   for row = 1, MESSAGE.noise.rows do
      local seed = picture * 97 + row
      local w = 4 + noise(seed) * LONGEST_DASH
      View.rect_fill(
         noise(seed + 0.3) * (FIELD.width - w), noise(seed + 0.6) * (FIELD.height - DASH_HEIGHT), w, DASH_HEIGHT,
         gfx.COLOR_LIGHT_GRAY, alpha
      )
   end
end

---@param time number
local function draw_screen_lines(time)
   for y = 0, FIELD.bottom, SCANLINE_GAP do
      View.rect_fill(0, y, FIELD.width, 1, gfx.COLOR_BLACK, MESSAGE.scanline_alpha)
   end
   local band = MESSAGE.band
   local top = time * band.speed % (FIELD.height + band.height) - band.height
   local from, to = math.max(top, 0), math.min(top + band.height, FIELD.height)
   View.rect_fill(0, from, FIELD.width, to - from, gfx.COLOR_WHITE, band.alpha)
end

function BossMessage.draw()
   local message = assert(State.boss_message)
   local picture = message.time * MESSAGE.flicker.rate // 1
   local is_static = message.state == "static"
   Stars.draw_sky(State.sky)
   View.rect_fill(0, 0, FIELD.width, FIELD.height, gfx.COLOR_BLACK)
   View.rect_fill(0, 0, FIELD.width, FIELD.height, gfx.COLOR_DARK_BLUE, 0.4)
   if not is_static then
      draw_boss(message, picture)
      draw_phrase(voice_time(message))
   end
   draw_noise(picture, is_static and MESSAGE.noise.static_alpha or MESSAGE.noise.alpha)
   draw_screen_lines(message.time)
   View.border(gfx.COLOR_RED)
end

return BossMessage
