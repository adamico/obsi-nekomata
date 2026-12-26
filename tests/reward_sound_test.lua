local Audio = require("src.audio")
local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Score = require("src.score")
local WaveFsm = require("src.wave_fsm")
local H = require("tests.helper")
local equal, near = H.equal, H.near

---@param name string
---@param run fun()
---@return SoundCall[] starts of the sound, oldest first
local function starts_of(name, run)
   return H.matching(H.record_sounds(run), {call = "synth.sfx", name = name})
end

---@param freq number
---@return number semitones above F4
local function above_f4(freq)
   return 12 * math.log(freq / 349.23, 2)
end

---Lands shots on one Enemy, far enough apart for each of them to be heard.
---@param e Enemy
---@param count integer
---@return number[] pitches of the Combo sounds, in semitones above F4
local function land_hits(e, count)
   local pitches = {}
   for _, made in ipairs(starts_of("combo_hit", function()
      for _ = 1, count do
         e.timers.invincible = 0
         Bullet.spawn(e.x, e.y, "normal", "player")
         Combat.update_bullets(State.game)
         Audio.update(0.1)
      end
   end)) do pitches[#pitches + 1] = above_f4(made.freq) end
   return pitches
end

---@return Enemy
local function tough_enemy()
   local e = H.place("p", "still", 80, 100)
   e.health = 100
   return e
end

return {
   ["Combo hits rise through F natural minor for eight hits, then stay"] = function()
      H.new_game()
      local pitches = land_hits(tough_enemy(), 11)
      local bottom = pitches[1]
      near(bottom % 12, 0, "the first note is an F")
      for hit, semitones in ipairs({0, 2, 3, 5, 7, 8, 10, 12, 12, 12, 12}) do
         near(pitches[hit] - bottom, semitones, "hit "..hit)
      end
   end,

   ["a new Combo starts from the bottom"] = function()
      local game = H.new_game()
      local e = tough_enemy()
      local first = land_hits(e, 3)[1]
      Score.break_combo(game)
      Audio.update(0.1)
      near(land_hits(e, 1)[1], first)
   end,

   ["hits in the same step make one Combo sound, and the next one shows how many there were"] = function()
      H.new_game()
      local e = tough_enemy()
      local function hit_three()
         for _, x in ipairs({40, 160, 280}) do
            H.place("p", "still", x, 60)
            Bullet.spawn(x, 60, "normal", "player")
         end
         Combat.update_bullets(State.game)
      end
      local together = starts_of("combo_hit", hit_three)
      equal(#together, 1, "sounds")
      near(together[1].pan, -0.375, "pan")
      Audio.update(0.1)
      near(land_hits(e, 1)[1] - above_f4(together[1].freq), 5, "the fourth hit")
   end,

   ["a multi-kill plays its sound once, however many Enemies it counts"] = function()
      for _, count in ipairs({2, 4}) do
         local game = H.new_game()
         game.player.x = 80
         local bullet = Bullet.spawn(80, 100, "piercing", "player")
         bullet.pierce = count
         for i = 1, count do H.place("p", "still", 80, 100 + i) end
         local made = starts_of("multi_kill", function()
            for _ = 1, count do Combat.update_bullets(game) end
            bullet.y = -100
            Combat.update_bullets(game)
            Audio.update(0.1)
            Combat.update_bullets(game)
         end)
         equal(#made, 1, "sounds for "..count.." kills")
         near(made[1].pan, -0.25, "pan")
      end
   end,

   ["a shockwave's multi-kill sounds as it ends, and a single kill has no such sound"] = function()
      for _, case in ipairs({{kills = 1, sounds = 0}, {kills = 3, sounds = 1}}) do
         local game = H.new_game()
         game.time_scale.effects = 1 / 60
         for i = 1, case.kills do H.place("p", "still", 80, 60 + i) end
         Combat.shockwave(80, 60, 40, {only_enemies = true})
         equal(H.count_sounds("multi_kill", function()
            for _ = 1, 60 do
               if not game.shockwaves[1].dead then Combat.update_shockwaves(game) end
            end
         end), case.sounds, "sounds for "..case.kills.." kills")
      end
   end,

   ["the Treasure is heard once, as it appears, from where it is"] = function()
      local game = H.new_game()
      game.formation_ready = true
      game.timers.treasure = 1 / 60
      local made = starts_of("treasure", function()
         WaveFsm.update(game, 1 / 60)
         equal(game.enemies[1].kind, "treasure")
         for _ = 1, 30 do H.step(1) end
      end)
      equal(#made, 1, "sounds")
      near(made[1].pan, 0, "pan")
   end,
}
