local AchievementRules = require("src.achievement_rules")
local Breakup = require("src.breakup")
local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local Enemy = require("src.enemy")
local Hud = require("src.hud")
local Player = require("src.player")
local Powerup = require("src.powerup")
local Score = require("src.score")
local SlowMotion = require("src.slow_motion")
local Stars = require("src.stars")
local Vfx = require("src.vfx")
local View = require("src.view")
local WaveFsm = require("src.wave_fsm")
local Wreck = require("src.wreck")

local Game = {}

local LISTS = {
   "bullets", "enemies", "powerups", "shockwaves", "particles", "texts", "bursts", "flashes", "pieces", "puffs",
}
local PANEL_COLOR = gfx.COLOR_BLACK

---@class LastCombo what the last combo paid, while it shows
---@field count integer
---@field bonus integer
---@field record boolean
---@field timers {display: number}

---@alias GameKind "run"|"tutorial"|"demo"

---The states of the wave machine, src/wave_fsm.lua.
---@alias GameState
---| "run_start" before the first Wave
---| "no_waves" for good, in a game without Waves
---| "combat"
---| "transition" from a cleared Wave to the next one
---| "boss_exploding"
---| "boss_defeated"
---| "ship_destroyed" while the ship's destruction plays
---| "over" for good, once it has played to its end

---@class Game a Run, a Tutorial or a Demo
---@field kind GameKind only a Run leaves something behind (src/run.lua)
---@field state GameState
---@field waves_held_open boolean? whether a Wave goes on when no Enemy is left
---@field timers table<string, number> next_wave, game_over, treasure, firework and combo
---@field start_wave integer the wave it started from
---@field seconds number how long it has lasted, until the ship is destroyed
---@field wave integer counted from 1 through all Cycles
---@field wave_time number seconds of fighting in this wave
---@field wave_bonus integer? what clearing the last wave paid
---@field bonus_mult integer?
---@field spawn_queue table[] cells from Waves.parse whose Enemies are still to come
---@field formation_ready boolean
---@field sway_x number
---@field sway_time number
---@field score integer
---@field combo integer
---@field best_combo integer
---@field last_combo LastCombo?
---@field deeds Deeds
---@field unlocked string[] names of the achievements that it unlocked
---@field has_unsaved_count boolean? whether it counted towards an achievement since the last save
---@field notice AchievementNotice?
---@field rank integer? a Run's place in the high scores, once the ship is destroyed
---@field player Ship
---@field shield table?
---@field wreck Wreck?
---@field shake Shake?
---@field slow_motions {timers: table<string, number>} by name in Config.SLOW_MOTIONS
---@field time_scale table<string, number> seconds that pass in this step, by name in Config.TIME_GROUPS
---@field bullets table[]
---@field enemies Enemy[]
---@field powerups table[]
---@field shockwaves table[]
---@field particles table[]
---@field texts table[]
---@field bursts Burst[]
---@field flashes SpriteFlash[]
---@field pieces Piece[]
---@field puffs Puff[]

---@param kind GameKind
---@param first_wave integer
---@return Game game it waits before its first wave; the other modules expect it in `State.game`
function Game.new(kind, first_wave)
   local game = {
      kind = kind,
      state = "run_start",
      timers = {next_wave = Config.TRANSITION_DURATION},
      start_wave = first_wave,
      seconds = 0,
      wave = first_wave - 1,
      wave_time = 0,
      spawn_queue = {},
      formation_ready = false,
      sway_x = 0, sway_time = 0,
      score = 0,
      combo = 0,
      best_combo = 0,
      player = Player.new(),
      unlocked = {},
   }
   for _, name in ipairs(LISTS) do game[name] = {} end
   game.deeds = AchievementRules.new_deeds()
   SlowMotion.reset(game)
   return game
end

local function remember_places(game)
   for _, name in ipairs(LISTS) do View.remember(game[name]) end
   View.remember({game.player, game.shield})
end

local function remove_dead(game)
   for _, name in ipairs(LISTS) do
      local list, kept = game[name], 0
      for i = 1, #list do
         local item = list[i]
         if not item.dead then
            kept += 1
            list[kept] = item
         end
      end
      for i = #list, kept + 1, -1 do list[i] = nil end
   end
end

---Steps the game and the sky behind it.
---@param game Game the one in `State.game`
---@param button_samples boolean[] whether the button was down since the last step, oldest first
---@param dt number seconds
function Game.step(game, button_samples, dt)
   Stars.update(State.sky, dt)
   if not Player.is_destroyed(game.player) then
      game.seconds += dt
   end
   remember_places(game)
   SlowMotion.update(game, dt)
   Player.update(game.player, button_samples, game.time_scale.ship)
   Powerup.update_active(game)
   Bullet.move(game)
   Enemy.update(game)
   Breakup.update(game, dt)
   Wreck.update(game, WaveFsm.end_explosion)
   if Player.is_destroyed(game.player) then
      Powerup.update(game)
      Combat.spend_shockwaves(game)
   else
      Combat.update_bullets(game)
      AchievementRules.watch_shots(game)
      Powerup.update(game)
      Combat.update_shockwaves(game)
      Combat.update_contacts(game)
   end
   Vfx.update(game, dt)
   Score.update(game, dt)
   WaveFsm.update(game, dt)
   remove_dead(game)
end

---Draws the sky over the whole screen, and what is on the field.
---@param game Game
function Game.draw_field(game)
   Stars.draw_backdrop()
   if game.shake then View.offset(game.shake.x, game.shake.y) end
   Stars.draw(State.sky)
   Vfx.draw_particles(game)
   Wreck.draw(game)
   Vfx.draw_bursts(game)
   Breakup.draw(game)
   Bullet.draw_light(game)
   Powerup.draw_shield(game)
   Player.draw_fx(game.player)
   Enemy.draw(game)
   Vfx.draw_smoke(game)
   Player.draw(game.player)
   Powerup.draw(game)
   Bullet.draw(game)
   Vfx.draw_texts(game)
   Combat.draw_shockwaves(game)
   View.begin()
end

---Draws what is around the field: the side panels, the border and the wave messages.
---@param game Game
function Game.draw_panels(game)
   View.margins(PANEL_COLOR)
   Stars.draw_border(State.sky)
   Hud.draw(game)
end

return Game
