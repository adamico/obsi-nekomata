local Audio = {}

local ONCE = {get_ready = true, wave_clear = true}

-- Seconds of music/<name>_intro.ogg before music/<name>.ogg starts looping.
local INTROS = {game_over = 6.241, victory = 6.241}

function Audio.play(name)
   return synth.sfx(require("instruments."..name))
end

function Audio.stop_charge()
   if State.charge_sound then
      synth.stop(State.charge_sound)
      State.charge_sound = nil
   end
end

function Audio.play_charge(name)
   Audio.stop_charge()
   State.charge_sound = Audio.play(name)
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

function Audio.update(dt)
   local intro = State.intro
   if not intro then return end
   intro.left -= dt
   if intro.left <= 0 then
      State.intro = nil
      music.loop(intro.next)
   end
end

return Audio
