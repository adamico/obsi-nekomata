local Audio = require("src.audio")
local Leaderboard = require("src.leaderboard")
local Stars = require("src.stars")
local View = require("src.view")
local Waves = require("src.waves")

local GameOver = {}

-- Ignores the button at first: the player may still be mashing it.
local BUTTON_DELAY = 0.75

function GameOver.enter()
   Audio.stop_charge()
   if State.game.rank == 1 then
      Audio.play_jingle("new_record", {name = "game_over", section = "loop"})
   else
      Audio.play_song("game_over", "intro")
   end
   Stars.calm(State.sky)
   State.end_screen = {
      rank = State.game.rank,
      delay = util.timer(BUTTON_DELAY),
   }
end

function GameOver.update(dt)
   Stars.update(State.sky, dt)
   local pressed = State.input.pressed
   State.end_screen.delay:update(dt)
   if State.end_screen.delay.left > 0 then return end
   if pressed.up then
      State.next_scene = "title"
   elseif pressed.button then
      State.next_scene = "game_play"
   end
   if State.next_scene then Audio.play("menu_confirm") end
end

function GameOver.draw()
   local game, rank = State.game, State.end_screen.rank
   local record = rank == 1
   Stars.draw_sky(State.sky)
   View.text_center("Game over", 14, gfx.COLOR_RED, 2)
   View.text_center("Score: "..game.score, 60, record and gfx.COLOR_YELLOW or gfx.COLOR_GREEN)
   if record and View.blink(1) then View.text_center("New record!", 44, gfx.COLOR_YELLOW) end
   View.text_center("Wave "..game.wave.."   Cycle "..Waves.cycle(game.wave), 78, gfx.COLOR_WHITE)
   View.text_center("Best combo: "..(game.best_combo > 0 and "x"..game.best_combo or "---"), 94, gfx.COLOR_WHITE)
   Leaderboard.draw(State.records, 130, rank)
   View.text_center("Up: title   Button: restart", 212, gfx.COLOR_WHITE)
end

return GameOver
