local Audio = require("src.audio")
local Bullet = require("src.bullet")
local H = require("tests.helper")
local equal, step = H.equal, H.step

---@type integer from the Boss's death to its burst, with the slow motion
local BURST_STEPS = 83

---@type table<string, boolean>
local STARTS = {["song.play"] = true, ["song.jump"] = true, ["music.play"] = true, ["music.loop"] = true}

---@param name string
---@param row integer|nil counting from 0
---@return string|nil section
local function section_at(name, row)
   if not row then return nil end
   local sections = Audio.sections(name)
   if #sections == 1 then return nil end
   for _, section in ipairs(sections) do
      if section.row == row then return section.name end
   end
   error(name.." has no section at row "..row)
end

---The music that starts during `run`, and the Boss's explosion.
---@param run fun()
---@return string names oldest first, those of Songs with their section
local function heard(run)
   local names = {}
   for _, made in ipairs(H.record_sounds(run)) do
      if STARTS[made.call] then
         local name = made.name or State.song.name
         local section = section_at(name, made.row)
         names[#names + 1] = name..(section and " "..section or "")
      elseif made.name == "boss_explosion" then
         names[#names + 1] = made.name
      end
   end
   return table.concat(names, ", ")
end

---@param wave integer
---@return table game with a ship that nothing hurts
local function fight(wave)
   local game = H.start_wave(wave)
   H.step_until(function() return game.player.state == "moving" end)
   game.player.timers.invincible = math.huge
   return game
end

---@param boss table
local function wound(boss)
   boss.timers.invincible = 0
   H.shoot(boss)
end

---@param game table
local function kill_boss(game)
   game.enemies[1].health = 1
   wound(game.enemies[1])
end

---@param game table
local function expose_ship(game)
   game.player.timers.invincible = 0
   Bullet.spawn(game.player.x, game.player.y, "normal", "enemy")
end

local function reload()
   H.reload_audio()
   step(1)
end

return {
   ["in every Cycle a warning plays as the Boss flies in, and is over when the Boss Song starts with the fight"] = function()
      for _, wave in ipairs({10, 20, 30}) do
         local game = H.start_wave(wave)
         equal(heard(function() step(1) end), "boss_warning", "as Boss "..wave.." flies in")
         equal(heard(function()
            H.step_until(function()
               local was_over = Audio.is_jingle_over()
               if State.song then equal(was_over, true, "warning over") end
               return State.song
            end)
         end), "boss steady", "as the fight with Boss "..wave.." starts")
         equal(game.player.state, "pacifist")
      end
   end,

   ["the Boss Song turns frantic once, when half the health that the Boss started with is gone"] = function()
      for wave, half in pairs({[10] = 25, [20] = 31.25}) do
         local game = fight(wave)
         local boss = game.enemies[1]
         boss.health = half + 1.5
         equal(heard(function() wound(boss) end), "", "above half with Boss "..wave)
         boss.health = half + 1
         equal(heard(function() wound(boss) end), "boss frantic", "at half with Boss "..wave)
         equal(heard(function()
            wound(boss)
            wound(boss)
         end), "", "below half with Boss "..wave)
      end
   end,

   ["the Boss Song can change section after any bar"] = function()
      local data = require("songs.boss")
      for name, phrase in pairs(data.phrases) do equal(#phrase.steps, 4 * phrase.steps_per_beat, name) end
      for name, chain in pairs(data.chains) do equal(#chain, 1, name) end
   end,

   ["hurting the Boss brings no music back"] = function()
      local game = fight(10)
      Audio.stop_music()
      game.enemies[1].health = 25
      equal(heard(function() wound(game.enemies[1]) end), "")
      equal(State.song, nil)
   end,

   ["the Boss's death stops the music, and its explosion takes the place of the kill sound"] = function()
      local game = fight(10)
      local boss = game.enemies[1]
      boss.x, boss.health = 80, 1
      local calls = H.record_sounds(function() wound(boss) end)
      equal(H.count_calls(calls, "song.stop", nil), 1, "stops of the Boss Song")
      equal(H.count_calls(calls, "synth.sfx", "kill"), 0, "kill sounds")
      equal(H.count_calls(calls, "synth.sfx", "boss_explosion"), 1, "explosions")
      H.near(H.matching(calls, {name = "boss_explosion"})[1].pan, -0.25, "its place")
   end,

   ["a Boss that dies last goes from the explosion straight to victory"] = function()
      for _, wave in ipairs({10, 20, 30}) do
         local game = fight(wave)
         equal(heard(function() kill_boss(game) end), "boss_explosion")
         equal(heard(function() step(BURST_STEPS - 1) end), "", "until the burst")
         equal(heard(function() step(1) end), "victory", "at the burst")
      end
   end,

   ["the Cycle's combat Song plays with all its layers until the last Enemy is gone, then victory"] = function()
      for wave, song_name in pairs({[10] = "combat_1", [20] = "combat_2", [30] = "combat_3", [40] = "combat_1"}) do
         local game = fight(wave)
         local minion = H.place("p", "waiting", 20, 200)
         equal(heard(function() kill_boss(game) end), "boss_explosion")
         equal(heard(function() step(BURST_STEPS - 1) end), "", "until the burst")
         equal(heard(function() step(1) end), song_name.." waves_7", "at the burst")
         equal(heard(function() step(120) end), "", "while a minion is left")
         equal(heard(function() H.shoot(minion) end), "victory", "after the last minion")
         equal(State.song, nil, "Song")
      end
   end,

   ["when the last Enemy goes during the explosion, only victory follows"] = function()
      for _, wait in ipairs({0, 20, BURST_STEPS - 2}) do
         local game = fight(10)
         local minion = H.place("p", "waiting", 20, 200)
         equal(heard(function()
            if wait == 0 then Bullet.spawn(minion.x, minion.y, "normal", "player") end
            kill_boss(game)
            step(wait)
            if wait > 0 then H.shoot(minion) end
         end), "boss_explosion", "killed after "..wait)
         equal(#game.enemies, 0, "enemies")
         equal(heard(function() H.step_until(function() return not game.wreck end) end), "victory", "at the burst")
      end
   end,

   ["the next Formation waits for the end of the victory Jingle, and no firework goes off after it"] = function()
      for wave, song_name in pairs({[10] = "combat_2", [20] = "combat_3", [30] = "combat_1"}) do
         local game = fight(wave)
         kill_boss(game)
         step(BURST_STEPS)
         equal(game.state, "boss_defeated")
         local fireworks = H.count_sounds("firework", function()
            H.step_until(function()
               equal(game.wave, wave, "wave during the Jingle")
               step(1)
               return Audio.is_jingle_over()
            end)
         end)
         assert(fireworks > 0, "no firework")
         equal(game.wave, wave + 1, "wave as the Jingle ends")
         equal(State.song.name.." "..State.song.section, song_name.." quiet")
         equal(H.count_sounds("firework", function()
            H.step_until(function() return game.player.state == "moving" end)
            step(300)
         end), 0, "fireworks after the Jingle")
      end
   end,

   ["a ship destroyed during the explosion gets neither the combat Song nor victory"] = function()
      for _, wait in ipairs({0, 20, BURST_STEPS - 2}) do
         local game = fight(10)
         H.place("p", "waiting", 20, 100)
         game.player.health = 1
         equal(heard(function()
            if wait == 0 then expose_ship(game) end
            kill_boss(game)
            step(wait)
            if wait > 0 then
               expose_ship(game)
               step(1)
            end
         end), "boss_explosion", "destroyed after "..wait)
         equal(game.state, "ship_destroyed")
         equal(heard(function() H.step_until(function() return State.next_scene end) end), "", "until game over")
         equal(State.next_scene, "game_over")
      end
   end,

   ["a ship destroyed together with the last Enemy, or while the combat Song is back, gets no victory"] = function()
      for _, together in ipairs({true, false}) do
         local game = fight(10)
         local minion = H.place("p", "waiting", 20, 100)
         kill_boss(game)
         step(BURST_STEPS)
         game.player.health = 1
         equal(heard(function()
            if together then Bullet.spawn(minion.x, minion.y, "normal", "player") end
            expose_ship(game)
            H.step_until(function() return State.next_scene end)
         end), "")
         equal(State.next_scene, "game_over")
      end
   end,

   ["a live reload brings back the music of each part of the fight, and none during the explosion"] = function()
      local game = H.start_wave(10)
      step(10)
      equal(heard(reload), "boss_warning", "as the Boss flies in")
      H.step_until(function() return game.player.state == "moving" end)
      game.player.timers.invincible = math.huge
      equal(heard(reload), "boss steady", "at the start")
      game.enemies[1].health = 25
      wound(game.enemies[1])
      equal(heard(reload), "boss frantic", "after half its health")
      local minion = H.place("p", "waiting", 20, 200)
      kill_boss(game)
      step(20)
      equal(heard(reload), "", "during the explosion")
      H.step_until(function() return not game.wreck end)
      equal(heard(reload), "combat_1 waves_7", "with a minion left")
      H.shoot(minion)
      step(200)
      equal(heard(reload), "victory", "during the celebration")
      step(200)
      equal(game.state, "boss_defeated", "state before the Jingle's new end")
      H.step_until(function() return game.wave == 11 end)
      equal(Audio.is_jingle_over(), true)
   end,
}
