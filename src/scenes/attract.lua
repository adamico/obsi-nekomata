local Attract = require("src.attract")
local Title = require("src.scenes.title")

local AttractScene = {}

function AttractScene.enter()
   Attract.enter(State.attract)
end

---@param dt number
function AttractScene.update(dt)
   Attract.update(State.attract, dt)
end

function AttractScene.draw()
   local act = Attract.ACTS[State.attract.state]
   if act then act.draw() else Title.draw_high_scores() end
end

return AttractScene
