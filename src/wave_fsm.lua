local Config = require("src.config")
local Audio = require("src.audio")
local Enemy = require("src.enemy")
local Fsm = require("src.fsm")
local Leaderboard = require("src.leaderboard")
local Player = require("src.player")
local Powerup = require("src.powerup")
local Score = require("src.score")
local SlowMotion = require("src.slow_motion")
local Stars = require("src.stars")
local Timers = require("src.timers")
local Vfx = require("src.vfx")
local Waves = require("src.waves")

local WaveFsm = {}

-- A treasure's drop would be wiped with the rest of the field if its death cleared
-- the wave, so the ship gets it at once. The enemies killed in this step are still
-- in the list; those killed earlier are not.
local function give_treasure(game)
   for _, e in ipairs(game.enemies) do
      if e.kind == "treasure" and e.drop and not e.drop.dead then Powerup.collect(game, e.drop) end
   end
end

-- Takes drops and shots off the field, and the ship out of play.
local function clear_field(game)
   give_treasure(game)
   game.powerups, game.bullets = {}, {}
   Player.exit(game.player)
end

-- Pays the bonus for a cleared wave, the boss's included.
local function pay_wave_bonus(game)
   game.wave_bonus, game.bonus_mult = Score.wave_bonus(game.wave, game.wave_time)
   game.score += game.wave_bonus
end

local machine = Fsm.new(
   "wave_clear:combat>transition,boss_killed:combat>boss_exploding,boss_defeated:boss_exploding>boss_defeated,"
   .."start_wave:run_start|transition|boss_defeated>combat,destroy_ship:*>ship_destroyed",
   {
      transition = function(game)
         pay_wave_bonus(game)
         clear_field(game)
         game.timers = {next_wave = Config.TRANSITION_DURATION}
         SlowMotion.trigger(game, "wave_clear")
         Stars.rush(State.sky)
         if Waves.is_boss(game.wave + 1) then Audio.stop_music() end
         Audio.play_on_beat("wave_clear", "quiet")
      end,
      combat = function(game)
         game.timers = {}
         game.wave += 1
         Stars.calm(State.sky)
         Stars.show_cycle(State.sky, Waves.cycle(game.wave))
         game.wave_time = 0
         game.formation_ready = false
         game.sway_x, game.sway_time = 0, 0
         game.spawn_queue = Waves.parse(Waves.definition(game.wave))
         if Waves.is_boss(game.wave) then
            Audio.play_jingle("boss_warning")
         else
            Audio.play_song(Waves.song(game.wave), "quiet")
         end
      end,
      boss_exploding = function(game)
         pay_wave_bonus(game)
         clear_field(game)
         game.timers = {}
      end,
      boss_defeated = function(game)
         game.timers = {firework = Config.FIREWORK_INTERVAL}
         Audio.play_jingle("victory")
         Vfx.shake(15)
         Stars.rush(State.sky)
      end,
      ship_destroyed = function(game)
         game.timers = {game_over = Config.SHIP_DESTRUCTION.duration}
         Audio.stop_music()
         Audio.play("ship_explosion", game.player.x)
         SlowMotion.replace(game, "ship_destroyed")
         Score.end_run(game)
         game.rank = Leaderboard.add(State.records, game.score)
      end,
   }
)

---@param game table
local function resume_combat_song(game)
   local last_wave = game.wave - 1
   Audio.play_song(Waves.song(last_wave), Waves.song_section(last_wave))
end

---Moves on once the Boss has burst: to the celebration, or to the rest of the fight if Enemies are left.
---@param game table
function WaveFsm.end_explosion(game)
   if game.state == "combat" then resume_combat_song(game) else machine:send(game, "boss_defeated") end
end

local function spawn(cell)
   Enemy.spawn(cell.kind, cell.row, cell.col, cell.entry)
end

local function update_spawn_queue(game)
   local waiting = {}
   for _, cell in ipairs(game.spawn_queue) do
      Timers.update(cell, game.time_scale.enemies, spawn)
      if Timers.active(cell, "delay") then waiting[#waiting + 1] = cell end
   end
   game.spawn_queue = waiting
end

local function count_enemies(game)
   local alive, entering = 0, 0
   for _, e in ipairs(game.enemies) do
      if not e.dead then
         alive += 1
         if e.state == "entering" then entering = entering + 1 end
      end
   end
   return alive, entering
end

local function sway(game)
   game.sway_time += game.time_scale.enemies
   game.sway_x = math.sin(game.sway_time * Config.FORMATION.sway_speed) * Config.FORMATION.sway_range
end

local TIMER_CALLBACKS = {
   combo = Score.break_combo,
   next_wave = function(game) machine:send(game, "start_wave") end,
   game_over = function() State.next_scene = "game_over" end,
   treasure = function()
      local treasure = Enemy.spawn("treasure", 0, 1, "center")
      Audio.play("treasure", treasure.x)
   end,
   firework = function(game)
      local field = Config.FIELD
      local x, y = math.random(0, field.right), math.random(0, field.height * 3 // 4)
      Audio.play("firework", x)
      Vfx.particles(8, x, y, 240, 240, 20 / 60, math.random(9, 13))
      game.timers.firework = Config.FIREWORK_INTERVAL
   end,
}

local function update_timers(game, dt)
   Timers.update(game, dt, function(_, name) TIMER_CALLBACKS[name](game) end)
end

-- The wave's time runs once its formation is full.
local function start_fight(game)
   game.formation_ready = true
   game.timers.treasure = Config.TREASURE_DELAY
   Player.enter(game.player)
end

local function end_wave(game)
   Score.break_combo(game)
   if Waves.is_boss(game.wave) then
      machine:send(game, "boss_killed")
      if not game.wreck then machine:send(game, "boss_defeated") end
   else
      Leaderboard.unlock_wave(State.records, game.wave + 1)
      machine:send(game, "wave_clear")
   end
end

local function update_combat(game, dt)
   update_spawn_queue(game)
   local alive, entering = count_enemies(game)
   local all_spawned = #game.spawn_queue == 0
   if all_spawned and entering == 0 and not game.formation_ready then start_fight(game) end
   if all_spawned and alive == 0 then
      end_wave(game)
      return
   end
   if not game.formation_ready then return end
   game.wave_time += dt
   sway(game)
   update_timers(game, dt)
end

---@param game table
---@param dt number seconds, not slowed by slow motion
local function update_celebration(game, dt)
   if Audio.is_jingle_over() then machine:send(game, "start_wave") else update_timers(game, dt) end
end

local UPDATES = {combat = update_combat, boss_defeated = update_celebration}

---@param game table
---@param dt number seconds, not slowed by slow motion
function WaveFsm.update(game, dt)
   if Player.is_destroyed(game.player) and machine:send(game, "destroy_ship") then return end
   if game.state == "ship_destroyed" and game.formation_ready then sway(game) end
   local update = UPDATES[game.state] or update_timers
   update(game, dt)
end

return WaveFsm
