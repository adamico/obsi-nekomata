local Config = require("src.config")
local Timers = require("src.timers")

local Audio = {}

local SOUND, FIELD = Config.SOUND, Config.FIELD

local ONCE = {get_ready = true, wave_clear = true}

-- Seconds of music/<name>_intro.ogg before music/<name>.ogg starts looping.
local INTROS = {game_over = 6.241, victory = 6.241}

local BEAT = {track = 1, steps = 4}

---@class SongState
---@field name string the Song's file in `songs/`
---@field section string the section it plays or moves to when the bar ends
---@field waiting WaitingMusic|nil what starts on the next beat

---@class WaitingMusic
---@field music string the recording
---@field section string the section the Song starts again in at that moment
---@field beat integer|nil the beat of the bar that the Song was on, counting from 0

---@class AudioState the fields of `State` that belong to this module
---@field song SongState|nil the Song that plays
---@field recording string|nil the last recorded music started
---@field intro {next: string, left: number}|nil the loop that follows the recording, and the seconds until then
---@field charge_sound integer|nil the voice of the charge or burnout sound
---@field recent_sounds RecentSounds|nil the sounds that are too recent to start again

---@class SongSection
---@field name string the first chain of its first row
---@field row integer its first row, counting from 0

---@type integer|nil
local song_handle

---@param x number field pixels
---@return number pan from -1 on the left to 1 on the right
local function pan_at(x)
   return util.clamp((x - FIELD.center_x) / FIELD.center_x, -1, 1) * SOUND.max_pan
end

---@class RecentSounds
---@field timers table<string, number> seconds of real time until each sound can start again

---@return RecentSounds
local function recent_sounds()
   State.recent_sounds = State.recent_sounds or {timers = {}}
   return State.recent_sounds
end

---@param name string an instrument's file name
---@param x number|nil where on the field the sound comes from, nil for the middle
---@return integer voice
local function start(name, x)
   local voice = synth.sfx(require("instruments."..name))
   if x then synth.set_pan(voice, pan_at(x)) end
   return voice
end

---@param name string an instrument's file name
---@param x number|nil where on the field the sound comes from, nil for the middle
---@return integer|nil voice nil when the same sound started less than SOUND.repeat_delay ago
function Audio.play(name, x)
   local recent = recent_sounds()
   if Timers.active(recent, name) then return nil end
   recent.timers[name] = SOUND.repeat_delay
   return start(name, x)
end

function Audio.stop_charge()
   if State.charge_sound then
      synth.stop(State.charge_sound)
      State.charge_sound = nil
   end
end

---Starts the sound of a Charge or a Burnout in place of the last one. It is never held back,
---since the ship would then go without it for as long as it lasts.
---@param name string an instrument's file name
---@param x number where on the field the ship is
function Audio.play_charge(name, x)
   Audio.stop_charge()
   State.charge_sound = start(name, x)
end

---The sections of a Song or Jingle, in the order of its rows.
---@param name string
---@return SongSection[]
function Audio.sections(name)
   local sections = {}
   local starts = true
   for index, row in ipairs(require("songs."..name).rows) do
      if starts or row.loop_start then
         local chain
         for track = 8, 1, -1 do
            if row[track] and row[track] ~= "" then chain = row[track] end
         end
         sections[#sections + 1] = {name = chain or "empty", row = index - 1}
      end
      starts = row.loop_back or row.stop
   end
   return sections
end

---@param name string
---@param section string
---@return integer row
local function first_row(name, section)
   for _, candidate in ipairs(Audio.sections(name)) do
      if candidate.name == section then return candidate.row end
   end
   error("the song "..name.." has no section "..section, 0)
end

---@return integer|nil beat of the bar, counting from 0, nil when no Song plays
local function current_beat()
   if not song_handle then return nil end
   local _, _, step = song.position(song_handle, BEAT.track)
   return step and step // BEAT.steps
end

---@param playing SongState
---@param section string
local function start_song(playing, section)
   song_handle = song.compile(require("songs."..playing.name))
   song.play(song_handle, first_row(playing.name, section))
end

local function stop_song()
   if song_handle then song.stop(song_handle) end
   song_handle, State.song = nil, nil
end

---Starts a Song in one of its sections. If it plays already, it moves there when the bar ends.
---@param name string
---@param section string
function Audio.play_song(name, section)
   local playing = State.song
   if playing and playing.name == name and song_handle then
      if playing.section == section then return end
      playing.section = section
      if not playing.waiting then song.jump(song_handle, first_row(name, section)) end
      return
   end
   stop_song()
   if not ONCE[State.recording] then Audio.stop_music() end
   State.song = {name = name, section = section}
   start_song(State.song, section)
end

---@param name string
local function start_recording(name)
   State.intro, State.recording = nil, name
   if INTROS[name] then
      music.play(name.."_intro")
      State.intro = {next = name, left = INTROS[name]}
   elseif ONCE[name] then
      music.play(name)
   else
      music.loop(name)
   end
end

---Plays recorded music in place of the Song.
---@param name string
function Audio.music(name)
   stop_song()
   start_recording(name)
end

---Plays recorded music over the Song from its next beat, when the Song also starts again in
---another section. With no Song, the music starts at once.
---@param name string
---@param section string
function Audio.play_on_beat(name, section)
   local playing = State.song
   if not playing then
      start_recording(name)
      return
   end
   playing.section = section
   playing.waiting = {music = name, section = section, beat = current_beat()}
end

function Audio.stop_music()
   stop_song()
   State.intro, State.recording = nil, nil
   music.stop()
end

---@param playing SongState
---@param waiting WaitingMusic
local function start_waiting(playing, waiting)
   if song_handle then song.stop(song_handle) end
   playing.waiting = nil
   start_song(playing, waiting.section)
   start_recording(waiting.music)
   if playing.section ~= waiting.section then song.jump(song_handle, first_row(playing.name, playing.section)) end
end

---@param playing SongState
local function update_song(playing)
   local waiting = playing.waiting
   if waiting and (not song_handle or current_beat() ~= waiting.beat) then
      start_waiting(playing, waiting)
   elseif not song_handle then
      start_song(playing, playing.section)
   end
end

---@param dt number seconds of real time, which slow motion doesn't change
function Audio.update(dt)
   Timers.update(recent_sounds(), dt)
   if State.song then update_song(State.song) end
   local intro = State.intro
   if not intro then return end
   intro.left -= dt
   if intro.left <= 0 then
      State.intro = nil
      music.loop(intro.next)
   end
end

return Audio
