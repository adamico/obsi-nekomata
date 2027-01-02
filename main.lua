-- OBSI: a one-button space shooter, in Nekomata.
--
-- Everything that changes while the game runs lives in the global `State`,
-- so `nekomata dev` can reload code without restarting the run.

local Achievements = require("src.achievements")
local Attract = require("src.attract")
local Audio = require("src.audio")
local Clock = require("src.clock")
local Config = require("src.config")
local Identity = require("src.identity")
local Input = require("src.input")
local Leaderboard = require("src.leaderboard")
local Online = require("src.online")
local Save = require("src.save")
local SecretCode = require("src.secret_code")
local Sprites = require("src.sprites")
local Stars = require("src.stars")
local View = require("src.view")

local SCENES = {
   title = require("src.scenes.title"),
   game_play = require("src.scenes.game_play"),
   game_over = require("src.scenes.game_over"),
   attract = require("src.scenes.attract"),
   boss_message = require("src.scenes.boss_message"),
   achievements = require("src.scenes.achievements"),
}

function _config()
   ---@type Nekomata.Config
   return {
      name = "OBSI",
      game_id = Config.GAME_ID,
      game_width = Config.SCREEN.width,
      game_height = Config.SCREEN.height,
      max_fps = 240, -- to draw on every refresh of the display; the game itself runs at 60 (src/clock.lua)
      network = true,
      sprite_size = Sprites.CELL,
      icon = Sprites.icon(),
   }
end

local function enter_scene(name)
   State.scene = name
   State.next_scene = nil
   SCENES[name].enter()
end

---@class State: AudioState everything that changes while the game runs
---@field accumulator number seconds still to be played in game steps
---@field step_progress number how far the time is into the next step, from 0 to 1
---@field time number seconds of game steps since the start
---@field scene string? a key of SCENES
---@field next_scene string? the scene to enter after this step
---@field records {scores: integer[], max_wave: integer}
---@field selected_wave integer
---@field save SaveLink
---@field input InputState
---@field sky Sky
---@field online Online
---@field identity Identity
---@field menu integer? the selected line of the title screen
---@field attract AttractMode
---@field achievements Achievements.Book
---@field secret_code SecretCode
---@field boss_message BossMessage? the one that shows, or the last one
---@field posting_panel PostingPanel? while it is open over the high scores
---@field game Game? the Run, Tutorial or Demo being played, or the last one unless it was a Demo
---@field end_screen EndScreen? of the game over screen

function _init()
   local saved, link = Save.open()
   ---@type State
   State = {
      accumulator = 0,
      step_progress = 0,
      time = 0, -- seconds of game steps since the start
      records = Leaderboard.load(saved),
      selected_wave = 1,
      save = link,
      online = Online.load(saved),
      identity = Identity.load(saved),
      input = Input.new(),
      sky = Stars.new(),
      attract = Attract.new(),
      achievements = Achievements.load(saved),
      secret_code = SecretCode.new(),
   }
   enter_scene("title")
end

local function step(dt)
   State.time += dt
   SCENES[State.scene].update(dt)
   Input.end_step(State.input)
   if State.next_scene then enter_scene(State.next_scene) end
end

function _update(dt)
   Audio.update(dt)
   Input.poll(State.input)
   Online.update(State.online, dt)

   local steps
   steps, State.accumulator = Clock.advance(State.accumulator, dt)
   for _ = 1, steps do step(Clock.STEP) end
   State.step_progress = Clock.progress(State.accumulator)
end

function _draw()
   View.begin()
   SCENES[State.scene].draw()
end
