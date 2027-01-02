local Achievements = require("src.achievements")
local Config = require("src.config")
local Run = require("src.run")
local Waves = require("src.waves")

local AchievementRules = {}

local RULES = Config.ACHIEVEMENT_RULES

---@class Deeds what the achievements need to know about a game
---@field turned boolean whether a Tap or an unfinished Charge turned the ship in this Wave
---@field charged boolean whether a Charged Release fired in this Wave
---@field hurt boolean whether the ship lost health in this Wave
---@field wave_size integer how many Enemies this Wave's layout has
---@field misses integer shots missed in a row, a burst counting as one
---@field missed_bursts integer the same for whole bursts of Rapid Fire
---@field near_misses number[] when the latest Enemy shots just missed the ship, in `game.seconds`

---@return Deeds
function AchievementRules.new_deeds()
   return {
      turned = false, charged = false, hurt = false, wave_size = 0, misses = 0, missed_bursts = 0, near_misses = {},
   }
end

---@param game Game as a Wave starts, with all its Enemies still to come
function AchievementRules.start_wave(game)
   game.deeds = AchievementRules.new_deeds()
   game.deeds.wave_size = #game.spawn_queue
   if Run.counts(game) and Waves.cycle(game.wave) >= RULES.cycle then Achievements.unlock(game, "third_cycle") end
end

---@param game Game as its Wave has just been cleared
function AchievementRules.clear_wave(game)
   if not Run.counts(game) then return end
   local deeds, is_late = game.deeds, game.wave >= RULES.first_hard_wave
   if is_late and not deeds.hurt then Achievements.unlock(game, "wave_without_damage") end
   if is_late and not deeds.charged then Achievements.unlock(game, "wave_without_charged_shot") end
   if not deeds.turned then Achievements.unlock(game, "wave_with_full_charges") end
   Achievements.save_count(game)
end

---@param game Game as a Tap or an unfinished Charge turns the ship
function AchievementRules.turn(game)
   game.deeds.turned = true
end

---@param game Game
function AchievementRules.release_charge(game)
   game.deeds.charged = true
end

---@param game Game as the ship loses health
function AchievementRules.hurt_ship(game)
   game.deeds.hurt = true
   game.deeds.near_misses = {}
end

---@param game Game as a player's shot hits any Enemy, even one that stops it
function AchievementRules.hit(game)
   game.deeds.misses, game.deeds.missed_bursts = 0, 0
end

---@param game Game
---@return boolean
local function are_most_enemies_alive(game)
   local alive = 0
   for _, e in ipairs(game.enemies) do
      if e.of_layout and not e.dead then
         alive += 1
      end
   end
   return alive >= RULES.alive_share * game.deeds.wave_size
end

---@param game Game
---@param volley {fired: integer, missed: integer} all of it has missed
---@param kind string a key of Config.BULLETS
function AchievementRules.miss(game, volley, kind)
   if not Run.counts(game) then return end
   local deeds = game.deeds
   deeds.misses = are_most_enemies_alive(game) and deeds.misses + 1 or 0
   if deeds.misses >= RULES.misses then Achievements.unlock(game, "misses_in_a_row") end
   if kind == "charged" then return end
   deeds.missed_bursts = volley.fired == Config.POWERUPS.rapid_fire.shots and deeds.missed_bursts + 1 or 0
   if deeds.missed_bursts >= RULES.missed_bursts then Achievements.unlock(game, "missed_bursts_in_a_row") end
end

---@param game Game
function AchievementRules.combo(game)
   if Run.counts(game) and game.combo >= RULES.combo then Achievements.unlock(game, "combo") end
end

---@param game Game
---@param kind string a key of Config.ENEMIES
function AchievementRules.destroy_enemy(game, kind)
   if not Run.counts(game) or kind == "treasure" then return end
   Achievements.count(game, "enemies_destroyed")
   if Config.ENEMIES[kind].kind == "boss" then Achievements.unlock(game, "boss_beaten") end
end

---@param game Game
local function count_near_miss(game)
   local recent = {game.seconds}
   for _, at in ipairs(game.deeds.near_misses) do
      if game.seconds - at <= RULES.near_miss_duration then recent[#recent + 1] = at end
   end
   game.deeds.near_misses = recent
   if #recent >= RULES.near_misses then Achievements.unlock(game, "near_misses") end
end

---@param a table
---@param b table
---@return number
local function distance(a, b)
   return util.vec_dist(a, b)
end

---Follows the Enemies' shots past the ship. A shot that could have hit it but went through doesn't count.
---@param game Game after this step's hits
function AchievementRules.watch_shots(game)
   if not Run.counts(game) then return end
   local ship = game.player
   for _, shot in ipairs(game.bullets) do
      if shot.owner == "enemy" and not shot.dead and not shot.has_passed then
         local reach = shot.size + ship.size
         shot.closest = math.min(shot.closest or math.huge, distance(shot, ship))
         shot.has_passed = shot.y > ship.y + reach
         if shot.has_passed and shot.closest > reach and shot.closest <= RULES.near_miss_distance then
            count_near_miss(game)
         end
      end
   end
end

return AchievementRules
