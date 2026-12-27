-- The five best scores and the furthest wave reached, kept in the save file.
local Config = require("src.config")
local Save = require("src.save")
local View = require("src.view")

local Leaderboard = {}

local SIZE = 5

local function save(records)
   Save.write({version = Config.RULES_VERSION, scores = records.scores, max_wave = records.max_wave})
end

local function valid_max_wave(value)
   if type(value) ~= "number" then return 1 end
   return math.tointeger(util.clamp(value // 1, 1, Config.WAVES_PER_CYCLE))
end

-- Always SIZE whole numbers from the highest down, whatever was saved.
local function valid_scores(saved)
   local scores = {}
   if type(saved) == "table" then
      for _, score in ipairs(saved) do
         score = type(score) == "number" and math.tointeger(score)
         if score and score > 0 then scores[#scores + 1] = score end
      end
   end
   table.sort(scores, function(a, b) return a > b end)
   for i = 1, SIZE do scores[i] = scores[i] or 0 end
   return table.move(scores, 1, SIZE, 1, {})
end

-- An older save keeps its unlocked waves and starts an empty score table. A save
-- that was damaged or edited by hand must not stop the game from starting.
---@param saved table<string, any> the save's fields
---@return {scores: integer[], max_wave: integer} records
function Leaderboard.load(saved)
   return {
      scores = valid_scores(saved.version == Config.RULES_VERSION and saved.scores),
      max_wave = valid_max_wave(saved.max_wave),
   }
end

-- Stores the score if it makes the table, and returns its rank or nil.
function Leaderboard.add(records, score)
   for rank = 1, SIZE do
      if score > records.scores[rank] then
         table.insert(records.scores, rank, score)
         records.scores[SIZE + 1] = nil
         save(records)
         return rank
      end
   end
end

function Leaderboard.unlock_wave(records, wave)
   wave = math.min(wave, Config.WAVES_PER_CYCLE)
   if wave <= records.max_wave then return end
   records.max_wave = wave
   save(records)
end

---@param rank integer
---@param score integer
---@return string
local function row_text(rank, score)
   return rank..". "..(score > 0 and score or "---")
end

---@param records {scores: integer[], max_wave: integer}
---@param y number the first row's top
---@param highlighted_rank integer?
function Leaderboard.draw(records, y, highlighted_rank)
   View.text_center("High scores", y - View.ROW_HEIGHT, gfx.COLOR_RED)
   for i, score in ipairs(records.scores) do
      local color = i == highlighted_rank and gfx.COLOR_YELLOW or gfx.COLOR_WHITE
      View.text_center(row_text(i, score), y + (i - 1) * View.ROW_HEIGHT, color)
   end
end

---Draws the scores in a column, to go beside the online ones.
---@param records {scores: integer[], max_wave: integer}
---@param x number the column's left side
---@param y number the first row's top
function Leaderboard.draw_column(records, x, y)
   View.text("Your top "..SIZE, x, y - View.ROW_HEIGHT, gfx.COLOR_RED)
   for i, score in ipairs(records.scores) do
      View.text(row_text(i, score), x, y + (i - 1) * View.ROW_HEIGHT, gfx.COLOR_WHITE)
   end
end

return Leaderboard
