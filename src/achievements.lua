local Audio = require("src.audio")
local Config = require("src.config")
local Library = require("src.libraries.achievements")
local Save = require("src.save")
local Timers = require("src.timers")

local Achievements = {}

Library.setup({list = Config.ACHIEVEMENTS})

---@class AchievementConfig: Achievements.Entry
---@field id string for good: it is in the saves of the players
---@field name string
---@field rule string what to do for it
---@field secret boolean? whether the list keeps it to itself until it is unlocked

---@class AchievementNotice the unlocked achievement that shows during a Run
---@field name string
---@field timers {left: number} seconds

---@param saved table<string, any> the save's fields
---@return Achievements.Book
function Achievements.load(saved)
   return Library.new(saved.achievements)
end

---@param game Game
local function save(game)
   Save.write({achievements = Library.to_save(State.achievements)})
   game.has_unsaved_count = false
end

---@param game Game saves what it has counted
function Achievements.save_count(game)
   if game.has_unsaved_count then save(game) end
end

---@param game Game
---@param id string
local function record(game, id)
   for _, entry in ipairs(Config.ACHIEVEMENTS) do
      if entry.id == id then game.unlocked[#game.unlocked + 1] = entry.name end
   end
   save(game)
end

---@param game Game the Run that it happened in
---@param id string of an achievement without a goal
function Achievements.unlock(game, id)
   if Library.unlock(State.achievements, id) then record(game, id) end
end

---Counts one more towards a goal. Only `Achievements.save_count` and an unlock save it.
---@param game Game the Run that it happened in
---@param id string of an achievement with a goal
function Achievements.count(game, id)
   if Achievements.is_unlocked(id) then return end
   game.has_unsaved_count = true
   if Library.add(State.achievements, id) then record(game, id) end
end

---@param id string
---@return boolean
function Achievements.is_unlocked(id)
   return State.achievements.unlocked[id] == true
end

---@param id string
---@return integer
function Achievements.progress(id)
   return State.achievements.counts[id] or 0
end

---@return integer
function Achievements.count_unlocked()
   local count = 0
   for _, entry in ipairs(Config.ACHIEVEMENTS) do
      if Achievements.is_unlocked(entry.id) then
         count += 1
      end
   end
   return count
end

---Shows what was unlocked, one after the other.
---@param game Game
---@param dt number seconds of real time
function Achievements.update_notice(game, dt)
   if game.notice then Timers.update(game.notice, dt, function() game.notice = nil end) end
   if game.notice then return end
   local entry = Library.next_unlocked(State.achievements)
   if not entry then return end
   game.notice = {name = entry.name, timers = {left = Config.ACHIEVEMENT_NOTICE_DURATION}}
   Audio.play("achievement")
end

---Leaves out the notices that are still to come.
function Achievements.skip_notices()
   while Library.next_unlocked(State.achievements) do end
end

return Achievements
