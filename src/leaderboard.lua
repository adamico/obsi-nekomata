-- The five best scores and the furthest wave reached, kept in the save file.
local Config = require("src.config")
local View = require("src.view")

local Leaderboard = {}

-- Goes up when scores stop being comparable. Saves of the 128x128 version have
-- no version, and their scores were made under other rules.
local SAVE_VERSION = 2

local SIZE = 5
local ROW_HEIGHT = 16

local function save(records)
   neko.save({version = SAVE_VERSION, scores = records.scores, max_wave = records.max_wave})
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
function Leaderboard.load()
   local readable, saved = pcall(neko.load) -- raises when the file isn't JSON
   if not readable or type(saved) ~= "table" then saved = {} end
   return {
      scores = valid_scores(saved.version == SAVE_VERSION and saved.scores),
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

function Leaderboard.draw(records, y, highlighted_rank)
   View.text_center("High scores", y - ROW_HEIGHT, gfx.COLOR_RED)
   for i, score in ipairs(records.scores) do
      local color = i == highlighted_rank and gfx.COLOR_YELLOW or gfx.COLOR_WHITE
      View.text_center(i..". "..(score > 0 and score or "---"), y + (i - 1) * ROW_HEIGHT, color)
   end
end

return Leaderboard
