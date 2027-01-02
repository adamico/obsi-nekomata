local Leaderboard = require("src.leaderboard")

local Run = {}

---@param game Game
---@return boolean
function Run.counts(game)
   return game.kind == "run"
end

---Unlocks the wave after the one that was cleared.
---@param game Game
function Run.unlock_next_wave(game)
   if Run.counts(game) then Leaderboard.unlock_wave(State.records, game.wave + 1) end
end

---Enters the final score in the High Scores.
---@param game Game
function Run.record_score(game)
   if Run.counts(game) then game.rank = Leaderboard.add(State.records, game.score) end
end

---@param game Game
---@return integer score the best one so far
function Run.best_score(game)
   local saved = State.records.scores[1]
   return Run.counts(game) and math.max(saved, game.score) or saved
end

return Run
