local Config = require("src.config")
local Timers = require("src.timers")

local Audio = {}

local SOUND, FIELD = Config.SOUND, Config.FIELD

local BEAT = {track = 1, steps = 4}
local PHRASE_ROWS = 8
local TITLE_SONG = "title"

---@type table<string, number> what the volumes in a sound's or a Song's file are multiplied by
local GAINS = {}
for _, group in pairs(Config.SOUND_GROUPS) do
   for _, name in ipairs(group.names) do
      local trim = group.trims and group.trims[name] or 0
      GAINS[name] = 10 ^ ((group.level + trim) / 20)
   end
end

---@alias SectionName "quiet"|"waves_1"|"waves_4"|"waves_7"|"steady"|"frantic"|"intro"|"loop"

---@class SongState
---@field name string the Song's file in `songs/`
---@field section SectionName the section it plays or moves to when the bar ends
---@field waiting WaitingJingle|nil what starts on the next beat
---@field left_at table<SectionName, integer> the row of each section, from 0, that the last cleared Wave broke off

---@class JingleState
---@field name string the Jingle's file in `songs/`
---@field timers {left: number} seconds of real time until it is over
---@field next SongStart|nil what plays after it

---@class SongStart
---@field name string the Song's file in `songs/`
---@field section SectionName the section it starts in

---@class WaitingJingle
---@field name string the Jingle's file in `songs/`
---@field section SectionName the section the Song starts again in at that moment
---@field beat integer|nil the beat of the bar that the Song was on, counting from 0

---@class AudioState the fields of `State` that belong to this module
---@field song SongState|nil the Song that plays
---@field jingle JingleState|nil the Jingle that plays
---@field charge_sound integer|nil the voice of the charge or burnout sound
---@field recent_sounds RecentSounds|nil the sounds that are too recent to start again
---@field title_only boolean|nil whether everything but the title Song is left out

---@class SongSection
---@field name string the first chain of its first row
---@field row integer its first row, counting from 0
---@field rows integer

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

---@param instrument table
---@param gain number
---@return table instrument the same one with another volume
local function at_gain(instrument, gain)
   return setmetatable({volume = (instrument.volume or 1) * gain}, {__index = instrument})
end

---@param name string an instrument's file name
---@param x number|nil where on the field the sound comes from, nil for the middle
---@param step integer|nil of the sound's scale in Config.SOUND.scales, counting from 1
---@return integer voice
local function start(name, x, step)
   local instrument = at_gain(require("instruments."..name), GAINS[name] or 1)
   local scale = SOUND.scales[name]
   if step and scale then
      local semitones = scale[math.min(step, #scale)]
      instrument.freq = instrument.freq * 2 ^ (semitones / 12)
   end
   local voice = synth.sfx(instrument)
   if x then synth.set_pan(voice, pan_at(x)) end
   return voice
end

---@param name string an instrument's file name
---@param x number|nil where on the field the sound comes from, nil for the middle
---@param step integer|nil of the sound's scale, counting from 1; past its end the last pitch stays
---@return integer|nil voice nil when it's left out, or started too recently, by Config.SOUND
function Audio.play(name, x, step)
   if State.title_only then return nil end
   local recent = recent_sounds()
   if Timers.active(recent, name) then return nil end
   recent.timers[name] = SOUND.repeat_delays[name] or SOUND.repeat_delay
   return start(name, x, step)
end

---@param voice integer|nil what `Audio.play` returned
function Audio.stop(voice)
   if voice then synth.stop(voice) end
end

function Audio.stop_charge()
   if State.charge_sound then
      synth.stop(State.charge_sound)
      State.charge_sound = nil
   end
end

---@param name "charging"|"burnout" replaces the one that plays, however recent
---@param x number where on the field the ship is
function Audio.play_charge(name, x)
   Audio.stop_charge()
   if State.title_only then return end
   State.charge_sound = start(name, x)
end

---@param instrument table
---@return number seconds that its pitch takes to rise
local function pitch_rise_duration(instrument)
   for _, mod in ipairs(instrument.parts[1].mods) do
      if mod.dest == synth.PITCH then return mod.attack / 1000 end
   end
   error("an instrument whose pitch doesn't rise")
end

---@param progress number of the Charge, from 0 to 1
---@param seconds number of real time since its sound started
function Audio.bend_charge(progress, seconds)
   if not State.charge_sound then return end
   local charging = require("instruments.charging")
   local semitones = SOUND.charge_rise * (progress - math.min(seconds / pitch_rise_duration(charging), 1))
   synth.set_freq(State.charge_sound, charging.freq * 2 ^ (semitones / 12))
end

---@param name string a Song or a Jingle
---@return SongSection[] sections in the order of its rows
function Audio.sections(name)
   local sections = {}
   local starts = true
   for index, row in ipairs(require("songs."..name).rows) do
      if starts or row.loop_start then
         local chain
         for track = 8, 1, -1 do
            if row[track] and row[track] ~= "" then chain = row[track] end
         end
         sections[#sections + 1] = {name = chain or "empty", row = index - 1, rows = 0}
      end
      sections[#sections].rows += 1
      starts = row.loop_back or row.stop
   end
   return sections
end

---@param name string
---@param section SectionName
---@return SongSection
local function find_section(name, section)
   for _, candidate in ipairs(Audio.sections(name)) do
      if candidate.name == section then return candidate end
   end
   error("the song "..name.." has no section "..section, 0)
end

---@param playing SongState
---@param name SectionName
---@return integer row the start of the section's next phrase, or its first row if it hasn't played
local function next_phrase_row(playing, name)
   local section, left_at = find_section(playing.name, name), playing.left_at[name]
   if not left_at then return section.row end
   return section.row + (left_at // PHRASE_ROWS + 1) * PHRASE_ROWS % section.rows
end

---@param playing SongState
local function remember_row(playing)
   local row = song_handle and song.row(song_handle)
   if not row then return end
   for _, section in ipairs(Audio.sections(playing.name)) do
      local row_in_section = row - section.row
      if row_in_section >= 0 and row_in_section < section.rows then playing.left_at[section.name] = row_in_section end
   end
end

---@return integer|nil beat of the bar, counting from 0, nil when no Song plays
local function current_beat()
   if not song_handle then return nil end
   local _, _, step = song.position(song_handle, BEAT.track)
   return step and step // BEAT.steps
end

---@param name string a Song or a Jingle
---@param bpm number|nil its own tempo when nil
---@return integer handle
function Audio.compile(name, bpm)
   local data = require("songs."..name)
   local instruments = {}
   for key, instrument in pairs(data.instruments) do instruments[key] = at_gain(instrument, GAINS[name] or 1) end
   return song.compile(setmetatable({bpm = bpm, instruments = instruments}, {__index = data}))
end

---@param playing SongState
---@param section SectionName
local function start_song(playing, section)
   song_handle = Audio.compile(playing.name)
   song.play(song_handle, find_section(playing.name, section).row)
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

---@param data table a Jingle's file
---@param bpm number
---@return number
local function jingle_seconds(data, bpm)
   return count_beats(data) * 60 / bpm
end

---@param name string
---@param next_song SongStart|nil what plays after it
local function start_jingle(name, next_song)
   local data = require("songs."..name)
   local bpm = State.song and require("songs."..State.song.name).bpm or data.bpm
   jingle_handle = Audio.compile(name, bpm)
   song.play(jingle_handle)
   State.jingle = {name = name, timers = {left = jingle_seconds(data, bpm)}, next = next_song}
end

local function stop_jingle()
   if jingle_handle then song.stop(jingle_handle) end
   jingle_handle, State.jingle = nil, nil
end

---@param name string starts in place of all other music, unless it plays already
---@param section SectionName where a Song that plays already goes when the bar ends
function Audio.play_song(name, section)
   if State.title_only and name ~= TITLE_SONG then return end
   local playing = State.song
   if playing and playing.name == name and song_handle then
      if playing.section == section then return end
      playing.section = section
      if not playing.waiting then song.jump(song_handle, next_phrase_row(playing, section)) end
      return
   end
   Audio.stop_music()
   State.song = {name = name, section = section, left_at = {}}
   start_song(State.song, section)
end

---@param name string only this Song moves
---@param section SectionName where it goes when the bar ends
function Audio.move_song(name, section)
   if State.song and State.song.name == name then Audio.play_song(name, section) end
end

---@param name string starts at once, in place of all other music
---@param next_song SongStart|nil the Song that starts when the Jingle is over
---@return number seconds until it is over, or would be if it's left out
function Audio.play_jingle(name, next_song)
   if State.title_only then
      local data = require("songs."..name)
      return jingle_seconds(data, data.bpm)
   end
   Audio.stop_music()
   start_jingle(name, next_song)
   return State.jingle.timers.left
end

---@param name string starts on the Song's next beat, in its tempo, or at once when no Song plays
---@param section SectionName where the Song starts again on that beat
function Audio.play_on_beat(name, section)
   if State.title_only then return end
   local playing = State.song
   if not playing then
      Audio.play_jingle(name)
      return
   end
   playing.section = section
   playing.waiting = {name = name, section = section, beat = current_beat()}
end

---Stops the Song and the Jingle, except a title Song that plays alone.
function Audio.stop_music()
   if State.title_only then return end
   stop_song()
   stop_jingle()
end

---Leaves out every sound, Song and Jingle but the title Song, until `Audio.restore`.
function Audio.cut_to_title()
   Audio.stop_charge()
   if State.song and State.song.name ~= TITLE_SONG then stop_song() end
   stop_jingle()
   State.title_only = true
end

---Lets everything sound again. What was left out doesn't start.
function Audio.restore()
   State.title_only = nil
end

---@param playing SongState
---@param waiting WaitingJingle
local function start_waiting(playing, waiting)
   remember_row(playing)
   if song_handle then song.stop(song_handle) end
   stop_jingle()
   playing.waiting = nil
   start_song(playing, waiting.section)
   start_jingle(waiting.name)
   if song_handle and playing.section ~= waiting.section then
      song.jump(song_handle, next_phrase_row(playing, playing.section))
   end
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
local function end_jingle(jingle)
   stop_jingle()
   if jingle.next then Audio.play_song(jingle.next.name, jingle.next.section) end
end

---@param jingle JingleState
---@param dt number seconds of real time
local function update_jingle(jingle, dt)
   if not jingle_handle then
      start_jingle(jingle.name, jingle.next)
      return
   end
   Timers.update(jingle, dt, end_jingle)
end

---@param dt number seconds of real time, which slow motion doesn't change
function Audio.update(dt)
   Timers.update(recent_sounds(), dt)
   if State.jingle then update_jingle(State.jingle, dt) end
   if State.song then update_song(State.song) end
end

return Audio
