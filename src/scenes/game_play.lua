local Achievements = require("src.achievements")
local Audio = require("src.audio")
local Game = require("src.game")
local Stars = require("src.stars")
local Waves = require("src.waves")

local GamePlay = {}

function GamePlay.enter()
   State.game = Game.new("run", State.selected_wave)
   Stars.rush(State.sky)
   Stars.show_cycle(State.sky, Waves.cycle(State.selected_wave))
   Audio.play_jingle("get_ready")
end

---@param dt number
function GamePlay.update(dt)
   local game = assert(State.game)
   Game.step(game, State.input.samples, dt)
   Achievements.update_notice(game, dt)
   if game.state == "over" then State.next_scene = "game_over" end
end

function GamePlay.draw()
   Game.draw_field(State.game)
   Game.draw_panels(State.game)
end

return GamePlay
