local Config = require("src.config")
local Timers = require("src.timers")

local Audio = {}

local SOUND, FIELD = Config.SOUND, Config.FIELD

-- Seconds of music/<name>_intro.ogg before music/<name>.ogg starts looping.
local INTROS = {game_over = 6.241}

local BEAT = {track = 1, steps = 4}

---@class SongState
---@field name string the Song's file in `songs/`
---@field section string the section it plays or moves to when the bar ends
---@field waiting WaitingJingle|nil what starts on the next beat

---@class JingleState
---@field name string the Jingle's file in `songs/`
---@field left number seconds of real time until it is over
---@field next SongStart|nil what plays after it

---@class SongStart
---@field name string the Song's file in `songs/`
---@field section string the section it starts in

---@class WaitingJingle
---@field name string the Jingle's file in `songs/`
---@field section string the section the Song starts again in at that moment
---@field beat integer|nil the beat of the bar that the Song was on, counting from 0

---@class AudioState the fields of `State` that belong to this module
---@field song SongState|nil the Song that plays
---@field jingle JingleState|nil the Jingle that plays
---@field intro {next: string, left: number}|nil the loop that follows the recording, and the seconds until then
---@field charge_sound integer|nil the voice of the charge or burnout sound
---@field recent_sounds RecentSounds|nil the sounds that are too recent to start again

---@class SongSection
---@field name string the first chain of its first row
---@field row integer its first row, counting from 0

---@type integer|nil
local song_handle
---@type integer|nil
local jingle_handle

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
---@param step integer|nil of the sound's scale in Config.SOUND.scales, counting from 1
---@return integer voice
local function start(name, x, step)
   local instrument = require("instruments."..name)
   local scale = step and SOUND.scales[name]
   if scale then
      local semitones = scale[math.min(step, #scale)]
      instrument = setmetatable({freq = instrument.freq * 2 ^ (semitones / 12)}, {__index = instrument})
   end
   local voice = synth.sfx(instrument)
   if x then synth.set_pan(voice, pan_at(x)) end
   return voice
end

---@param name string an instrument's file name
---@param x number|nil where on the field the sound comes from, nil for the middle
---@param step integer|nil of the sound's scale, counting from 1; past its end the last pitch stays
---@return integer|nil voice nil when the same sound started too recently, by Config.SOUND
function Audio.play(name, x, step)
   local recent = recent_sounds()
   if Timers.active(recent, name) then return nil end
   recent.timers[name] = SOUND.repeat_delays[name] or SOUND.repeat_delay
   return start(name, x, step)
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

---@param data table a song file's data
---@return number beats from its first row to its last
local function count_beats(data)
   local total = 0
   for _, row in ipairs(data.rows) do
      local longest = 0
      for track = 1, 8 do
         local beats = 0
         for _, entry in ipairs(data.chains[row[track]] or {}) do
            local phrase = data.phrases[type(entry) == "table" and entry.phrase or entry]
            beats += #phrase.steps / phrase.steps_per_beat
         end
         longest = math.max(longest, beats)
      end
      total += longest
   end
   return total
end

---@param name string
---@param next_song SongStart|nil what plays after it
local function start_jingle(name, next_song)
   local data = require("songs."..name)
   local bpm = State.song and require("songs."..State.song.name).bpm or data.bpm
   jingle_handle = song.compile(setmetatable({bpm = bpm}, {__index = data}))
   song.play(jingle_handle)
   State.jingle = {name = name, left = count_beats(data) * 60 / bpm, next = next_song}
end

local function stop_jingle()
   if jingle_handle then song.stop(jingle_handle) end
   jingle_handle, State.jingle = nil, nil
end

---Whether no Jingle plays or waits for the beat. It is true after a Jingle's length even where
---there is no sound, so the game can wait for it.
---@return boolean
function Audio.is_jingle_over()
   return not State.jingle and not (State.song and State.song.waiting)
end

---Starts a Song in one of its sections, in place of all other music. If it plays already, it
---moves there when the bar ends, and a Jingle over it plays on.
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
   Audio.stop_music()
   State.song = {name = name, section = section}
   start_song(State.song, section)
end

---Moves a Song to another of its sections when the bar ends. It does nothing when that Song doesn't play.
---@param name string
---@param section string
function Audio.move_song(name, section)
   if State.song and State.song.name == name then Audio.play_song(name, section) end
end

---Plays recorded music in place of all other music.
---@param name string
function Audio.music(name)
   Audio.stop_music()
   if INTROS[name] then
      music.play(name.."_intro")
      State.intro = {next = name, left = INTROS[name]}
   else
      music.loop(name)
   end
end

---Plays a Jingle at once, in place of all other music.
---@param name string
---@param next_song SongStart|nil the Song that starts when the Jingle is over
function Audio.play_jingle(name, next_song)
   Audio.stop_music()
   start_jingle(name, next_song)
end

---Plays a Jingle over the Song from its next beat, in the Song's tempo, when the Song also starts
---again in another section. With no Song, the Jingle starts at once.
---@param name string
---@param section string
function Audio.play_on_beat(name, section)
   local playing = State.song
   if not playing then
      Audio.play_jingle(name)
      return
   end
   playing.section = section
   playing.waiting = {name = name, section = section, beat = current_beat()}
end

function Audio.stop_music()
   stop_song()
   stop_jingle()
   State.intro = nil
   music.stop()
end

---@param playing SongState
---@param waiting WaitingJingle
local function start_waiting(playing, waiting)
   if song_handle then song.stop(song_handle) end
   stop_jingle()
   playing.waiting = nil
   start_song(playing, waiting.section)
   start_jingle(waiting.name)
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

---@param jingle JingleState
---@param dt number seconds of real time
local function update_jingle(jingle, dt)
   if not jingle_handle then
      start_jingle(jingle.name, jingle.next)
      return
   end
   jingle.left -= dt
   if jingle.left > 0 then return end
   stop_jingle()
   if jingle.next then Audio.play_song(jingle.next.name, jingle.next.section) end
end

---@param dt number seconds of real time, which slow motion doesn't change
function Audio.update(dt)
   Timers.update(recent_sounds(), dt)
   if State.jingle then update_jingle(State.jingle, dt) end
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
