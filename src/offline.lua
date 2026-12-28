local Config = require("src.config")
local Save = require("src.save")

local Offline = {}

local MONTHS = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"}

---@param value any
---@param lowest integer
---@return integer?
local function whole(value, lowest)
   local number = type(value) == "number" and math.tointeger(value)
   return number and number >= lowest and number or nil
end

---@param value any
---@return table fields empty for anything but a table
local function fields_of(value)
   return type(value) == "table" and value or {}
end

---@param time integer? in seconds since 1970
---@return osdate? date nil for a time that no calendar holds
local function calendar(time)
   local _, date = pcall(os.date, "*t", time)
   return type(date) == "table" and date or nil
end

---@param value any a field of the save
---@return table fields empty when it was saved under another rules version
local function saved_under_these_rules(value)
   local saved = fields_of(value)
   return saved.rules == Config.RULES_VERSION and saved or {}
end

---@param fields table<string, any> of the save
---@return OnlineList? list nil when none was saved or it can't be read
function Offline.load_list(fields)
   local saved = saved_under_these_rules(fields.online_list)
   local date = whole(saved.date, 0)
   if not date or not calendar(date) or type(saved.entries) ~= "table" then return nil end
   local list = {entries = {}, date = date, fresh = false}
   for _, entry in ipairs(saved.entries) do
      entry = fields_of(entry)
      local rank, score = whole(entry.rank, 1), whole(entry.score, 1)
      local signed = type(entry.letters) == "string" and entry.letters:match(Config.ONLINE.letters_pattern)
      if rank and score and signed and #list.entries < Config.ONLINE.entries then
         list.entries[#list.entries + 1] = {rank = rank, letters = entry.letters, score = score}
      end
   end
   local own = fields_of(saved.own)
   local rank, score = whole(own.rank, 1), whole(own.score, 1)
   if rank and score then list.own = {rank = rank, score = score} end
   return list
end

---Dates a list that has just arrived, and saves it.
---@param list OnlineList
function Offline.keep_list(list)
   list.date, list.fresh = os.time(), true
   Save.write({
      online_list = {rules = Config.RULES_VERSION, date = list.date, entries = list.entries, own = list.own},
   })
end

---@param fields table<string, any> of the save
---@return Run? unsent the best run that the server hasn't answered for, nil when there is none or it can't be read
function Offline.load_unsent(fields)
   local saved = saved_under_these_rules(fields.unsent_run)
   local run = {
      score = whole(saved.score, 1), start_wave = whole(saved.start_wave, 1), wave = whole(saved.wave, 1),
      seconds = whole(saved.seconds, 0),
   }
   return run.score and run.start_wave and run.wave and run.seconds and run or nil
end

---@param run Run? nil to forget the one that was saved
function Offline.save_unsent(run)
   Save.write({
      unsent_run = run and {
         rules = Config.RULES_VERSION, score = run.score, start_wave = run.start_wave, wave = run.wave,
         seconds = run.seconds,
      } or {},
   })
end

---@param time integer in seconds since 1970
---@return string text such as "27 Dec", with the year when it isn't this one
function Offline.date_text(time)
   local date, today = assert(calendar(time)), assert(calendar(os.time()))
   local text = date.day.." "..MONTHS[date.month]
   return date.year == today.year and text or text.." "..date.year
end

return Offline
