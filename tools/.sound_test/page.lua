local Audio = require("src.audio")

local Page = {}

---@class SoundTestButton
---@field kind "sound"|"music"|"song"
---@field name string the file's name, without its extension
---@field label string
---@field row integer|nil the row of a song's section, counting from 0

---@class SoundTestPage
---@field buttons SoundTestButton[] songs, recorded music, then sounds
---@field music SoundTestButton|nil the last music or song started
---@field song integer|nil the handle of the song in `music`
---@field voices table<string, integer> the last voice of each sound
---@field steps table<string, integer> how often each sound was heard since the last stop

---@param names string[]
---@return SoundTestButton[]
local function music_buttons(names)
   local exists, buttons = {}, {}
   for _, name in ipairs(names) do exists[name] = true end
   for _, name in ipairs(names) do
      local loop = name:match("^(.+)_intro$")
      if not exists[loop] then buttons[#buttons + 1] = {kind = "music", name = name, label = name} end
   end
   return buttons
end

---@param name string
---@return SoundTestButton[]
local function section_buttons(name)
   local buttons = {}
   for index, section in ipairs(Audio.sections(name)) do
      local label = string.format("%s %d %s", name, index, section.name)
      buttons[index] = {kind = "song", name = name, label = label, row = section.row}
   end
   return buttons
end

---@param page SoundTestPage
local function stop_music(page)
   if page.song then song.stop(page.song) end
   if page.music and page.music.kind == "music" then Audio.stop_music() end
   page.music, page.song = nil, nil
end

---@param page SoundTestPage
---@param button SoundTestButton
local function play_section(page, button)
   if page.song and page.music.name == button.name and song.row(page.song) then
      song.jump(page.song, button.row)
   else
      stop_music(page)
      page.song = song.compile(require("songs."..button.name))
      song.play(page.song, button.row)
   end
   page.music = button
end

---@param page SoundTestPage
---@param name string
local function play_sound(page, name)
   local step = (page.steps[name] or 0) + 1
   local voice = Audio.play(name, nil, step)
   if voice then page.voices[name], page.steps[name] = voice, step end
end

---@param catalog {sounds: string[], music: string[], songs: string[]} names of the game's files
---@return SoundTestPage
function Page.new(catalog)
   local page = {buttons = {}, voices = {}, steps = {}}
   local function add(buttons) table.move(buttons, 1, #buttons, #page.buttons + 1, page.buttons) end
   for _, name in ipairs(catalog.songs) do add(section_buttons(name)) end
   add(music_buttons(catalog.music))
   for _, name in ipairs(catalog.sounds) do add({{kind = "sound", name = name, label = name}}) end
   return page
end

---@param page SoundTestPage
---@param button SoundTestButton
function Page.press(page, button)
   if button.kind == "sound" then
      play_sound(page, button.name)
   elseif button.kind == "song" then
      play_section(page, button)
   else
      stop_music(page)
      Audio.music(button.name)
      page.music = button
   end
end

---@param page SoundTestPage
function Page.stop(page)
   stop_music(page)
   synth.stop_all()
   page.voices, page.steps = {}, {}
end

---@param page SoundTestPage
---@param dt number seconds
function Page.update(page, dt)
   State.time = State.time + dt
   Audio.update(dt)
   if page.song and not song.row(page.song) then page.music, page.song = nil, nil end
end

---@param page SoundTestPage
---@param button SoundTestButton
---@return boolean
function Page.is_playing(page, button)
   local voice = page.voices[button.name]
   if button.kind == "sound" then return voice ~= nil and synth.is_playing(voice) end
   return page.music == button
end

return Page
