local Config = require("src.config")
local Fsm = require("src.fsm")
local Timers = require("src.timers")
local View = require("src.view")

local Online = {}

local ONLINE = Config.ONLINE
local ROWS = ONLINE.entries // 2

---@class OnlineEntry
---@field rank integer
---@field letters string
---@field score integer

---@class Online what the game knows of the online leaderboard, and its link to the server
---@field state "idle"|"connecting"|"asking"|"closing"
---@field timers {answer: number?, pause: number?} answer runs while the server is asked, pause between connections
---@field connection Nekomata.Connection? nil while idle
---@field entries OnlineEntry[]? the last list received, best first, nil before the first one

---@return Online
function Online.new()
   return {state = "idle", timers = {}}
end

local machine = Fsm.new(
   "connect:idle>connecting,opened:connecting>asking,finish:connecting|asking>closing,closed:*>idle",
   {
      connecting = function(online)
         online.timers = {answer = ONLINE.answer_duration}
         online.connection = net.connect(ONLINE.server.."/"..Config.GAME_ID)
      end,
      asking = function(online)
         online.connection:send(neko.to_json({type = "list", rules = Config.RULES_VERSION}))
      end,
      closing = function(online)
         online.timers = {}
         online.connection:close()
      end,
      idle = function(online)
         online.connection = nil
         online.timers = {pause = ONLINE.pause_duration}
      end,
   }
)

---@param line string
---@return string[] fields
local function split(line)
   local fields = {}
   for field in (line.."\t"):gmatch("([^\t]*)\t") do fields[#fields + 1] = field end
   return fields
end

---@type table<string, fun(answer: {entries: OnlineEntry[]}, fields: string[])> by a line's first field
local LINES = {
   entry = function(answer, fields)
      local rank, letters, score = math.tointeger(fields[2]), fields[3], math.tointeger(fields[4])
      if rank and score and letters:match("^%u%u%u$") and #answer.entries < ONLINE.entries then
         answer.entries[#answer.entries + 1] = {rank = rank, letters = letters, score = score}
      end
   end,
}

---@param text string an answer, as the server's README describes it
---@return {entries: OnlineEntry[]}? answer nil for a refusal
local function read_answer(text)
   local answer
   for line in text:gmatch("[^\n]+") do
      local fields = split(line)
      if not answer then
         if fields[1] ~= "list" then return nil end
         answer = {entries = {}}
      elseif LINES[fields[1]] then
         LINES[fields[1]](answer, fields)
      end
   end
   return answer
end

---@param online Online
---@param text string
local function receive(online, text)
   if online.state ~= "asking" then return end
   local answer = read_answer(text)
   if answer then online.entries = answer.entries end
   machine:send(online, "finish")
end

---Asks the server for the list, unless it was asked a moment ago. Call it in every step that shows the list.
---@param online Online
function Online.want_list(online)
   if not Timers.active(online, "pause") then machine:send(online, "connect") end
end

---@param online Online
---@param dt number
function Online.update(online, dt)
   if online.connection then
      for event in online.connection:events() do
         if event.type == "open" then
            machine:send(online, "opened")
         elseif event.type == "message" then
            receive(online, event.data)
         elseif event.type == "close" then
            machine:send(online, "closed")
         end
      end
   end
   Timers.update(online, dt, function(_, name)
      if name == "answer" then machine:send(online, "finish") end
   end)
end

---Draws the online top 10 in two columns.
---@param entries OnlineEntry[]
---@param x number the first column's left side
---@param y number the first row's top
function Online.draw(entries, x, y)
   View.text("Online top "..ONLINE.entries, x, y - View.ROW_HEIGHT, gfx.COLOR_RED)
   for i = 1, ONLINE.entries do
      local entry = entries[i]
      local column, row = (i - 1) // ROWS, (i - 1) % ROWS
      local rank_width = #tostring((column + 1) * ROWS)
      local rank = string.format("%"..rank_width.."d. ", entry and entry.rank or i)
      local text = rank..(entry and entry.letters.." "..entry.score or "---")
      View.text(text, x + column * ONLINE.column_width, y + row * View.ROW_HEIGHT, gfx.COLOR_WHITE)
   end
end

return Online
