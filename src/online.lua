local Config = require("src.config")
local Fsm = require("src.fsm")
local Timers = require("src.timers")
local View = require("src.view")

local Online = {}

local ONLINE = Config.ONLINE
local ROWS = ONLINE.entries // 2
local REQUEST_ORDER = {"post", "list"}

---@class OnlineEntry
---@field rank integer
---@field letters string
---@field score integer

---@class OnlineStanding the player's own place
---@field rank integer
---@field score integer their best

---@class OnlineList
---@field entries OnlineEntry[] best first
---@field own OnlineStanding? nil for a player without an entry, or who doesn't post

---@class Run what is sent about a run
---@field score integer
---@field start_wave integer
---@field wave integer the wave reached
---@field seconds number

---@class Online what the game knows of the online leaderboard, and its link to the server
---@field state "idle"|"connecting"|"asking"|"closing"
---@field timers {answer: number?, pause: number?} answer runs while the server is asked, pause between connections
---@field connection Nekomata.Connection? nil while idle
---@field wanted table<string, table> the requests still to send, by type. Each holds the message's fields
---@field asked string? the type of the request that waits for its answer
---@field list OnlineList? the last list received, nil before the first one
---@field posted OnlineStanding? the player's place once the last score posted has arrived
---@field refused string? the server's reason, once it has refused the last score posted

---@return Online
function Online.new()
   return {state = "idle", timers = {}, wanted = {}}
end

local machine

---Sends the next request, or finishes when there is none.
---@param online Online
local function ask_next(online)
   for _, type in ipairs(REQUEST_ORDER) do
      local message = online.wanted[type]
      if message then
         online.wanted[type] = nil
         online.asked = type
         online.timers = {answer = ONLINE.answer_duration}
         message.type, message.rules = type, Config.RULES_VERSION
         online.connection:send(neko.to_json(message))
         return
      end
   end
   machine:send(online, "finish")
end

machine = Fsm.new(
   "connect:idle>connecting,opened:connecting>asking,finish:connecting|asking>closing,closed:*>idle",
   {
      connecting = function(online)
         online.timers = {answer = ONLINE.answer_duration}
         online.connection = net.connect(ONLINE.server.."/"..Config.GAME_ID)
      end,
      asking = ask_next,
      closing = function(online)
         online.timers, online.wanted, online.asked = {}, {}, nil
         online.connection:close()
      end,
      idle = function(online, from)
         online.connection, online.asked = nil, nil
         online.timers = {pause = ONLINE.pause_duration}
         if from ~= "closing" then online.wanted = {} end
         if next(online.wanted) then machine:send(online, "connect") end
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

---@type table<string, fun(answer: OnlineList, fields: string[])> by a line's first field
local LINES = {
   entry = function(answer, fields)
      local rank, letters, score = math.tointeger(fields[2]), fields[3], math.tointeger(fields[4])
      if rank and score and letters:match("^%u%u%u$") and #answer.entries < ONLINE.entries then
         answer.entries[#answer.entries + 1] = {rank = rank, letters = letters, score = score}
      end
   end,
   own = function(answer, fields)
      local rank, score = math.tointeger(fields[2]), math.tointeger(fields[3])
      if rank and score then answer.own = {rank = rank, score = score} end
   end,
}

---@param text string an answer, as the server's README describes it
---@return OnlineList? answer nil for a refusal
---@return string? reason of a refusal
local function read_answer(text)
   local answer
   for line in text:gmatch("[^\n]+") do
      local fields = split(line)
      if not answer then
         if fields[1] == "refused" then return nil, fields[2] end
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
   local answer, reason = read_answer(text)
   if answer then online.list = answer end
   if online.asked == "post" then online.posted, online.refused = answer and answer.own, reason end
   ask_next(online)
end

---@param online Online
---@param type string
---@param message table<string, any> its fields, without the type and the rules version
local function want(online, type, message)
   online.wanted[type] = message
   machine:send(online, "connect")
end

---Asks the server for the list, unless it was asked a moment ago. Call it in every step that shows the list.
---@param online Online
---@param identity Identity
function Online.want_list(online, identity)
   if online.state ~= "idle" or Timers.active(online, "pause") then return end
   want(online, "list", {player = identity.posting and identity.id or nil})
end

---Sends a run's score at once. Only for a player who agreed to post and has letters.
---@param online Online
---@param identity Identity
---@param run Run
function Online.post(online, identity, run)
   online.posted, online.refused = nil, nil
   local waiting = online.wanted.post
   if waiting and waiting.score > run.score then return end
   want(online, "post", {
      player = identity.id, letters = identity.letters, score = run.score,
      start_wave = run.start_wave, wave = run.wave, seconds = math.floor(run.seconds),
   })
end

---@param online Online
---@return boolean whether the last score posted was refused for its letters
function Online.refused_letters(online)
   return online.refused == "letters"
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

---Draws the online top 10 in two columns, and the player's own rank under them when it's below 10.
---@param list OnlineList
---@param x number the first column's left side
---@param y number the first row's top
function Online.draw(list, x, y)
   View.text("Online top "..ONLINE.entries, x, y - View.ROW_HEIGHT, gfx.COLOR_RED)
   local own = list.own
   for i = 1, ONLINE.entries do
      local entry = list.entries[i]
      local column, row = (i - 1) // ROWS, (i - 1) % ROWS
      local rank_width = #tostring((column + 1) * ROWS)
      local rank = string.format("%"..rank_width.."d. ", entry and entry.rank or i)
      local text = rank..(entry and entry.letters.." "..entry.score or "---")
      local color = entry and own and entry.rank == own.rank and gfx.COLOR_YELLOW or gfx.COLOR_WHITE
      View.text(text, x + column * ONLINE.column_width, y + row * View.ROW_HEIGHT, color)
   end
   if own and own.rank > ONLINE.entries then
      View.text("Your rank: "..own.rank.."   Best: "..own.score, x, y + ROWS * View.ROW_HEIGHT, gfx.COLOR_YELLOW)
   end
end

return Online
