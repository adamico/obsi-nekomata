local Config = require("src.config")
local Timers = require("src.timers")

local Audio = {}

local SOUND, FIELD = Config.SOUND, Config.FIELD

local ONCE = {get_ready = true, wave_clear = true}

-- Seconds of music/<name>_intro.ogg before music/<name>.ogg starts looping.
local INTROS = {game_over = 6.241, victory = 6.241}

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

function Audio.music(name)
   State.intro = nil
   if INTROS[name] then
      music.play(name.."_intro")
      State.intro = {next = name, left = INTROS[name]}
   elseif ONCE[name] then
      music.play(name)
   else
      music.loop(name)
   end
end

function Audio.stop_music()
   State.intro = nil
   music.stop()
end

---@param dt number seconds of real time, which slow motion doesn't change
function Audio.update(dt)
   Timers.update(recent_sounds(), dt)
   local intro = State.intro
   if not intro then return end
   intro.left -= dt
   if intro.left <= 0 then
      State.intro = nil
      music.loop(intro.next)
   end
end

return Audio
