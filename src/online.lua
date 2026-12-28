local Config = require("src.config")
local Fsm = require("src.fsm")
local Identity = require("src.identity")
local Offline = require("src.offline")
local Timers = require("src.timers")
local View = require("src.view")

local Online = {}

local ONLINE = Config.ONLINE
local ROWS = ONLINE.entries // 2
local REQUEST_ORDER = {"remove", "post", "letters", "list"}
local CHANGES = {letters = true, remove = true}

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
---@field date integer when it arrived, in seconds since 1970
---@field fresh boolean false once the game tried to renew it and couldn't, and after a restart

---@class Run what is sent about a run
---@field score integer
---@field start_wave integer
---@field wave integer the wave reached
---@field seconds integer

---@class Online what the game knows of the online leaderboard, and its link to the server
---@field state "idle"|"connecting"|"asking"|"closing"
---@field timers {answer: number?, pause: number?} answer runs while the server is asked, pause between connections
---@field connection Nekomata.Connection? nil while idle
---@field wanted table<string, table?> the requests still to send, by type. Each holds the message's fields
---@field asked string? the type of the request that waits for its answer
---@field sent table<string, any>? the last message sent
---@field unsent Run? the best run that the server has neither taken nor refused for good
---@field list OnlineList? the last list received, nil before the first one
---@field renewed boolean? whether the last connection brought a list
---@field posted OnlineStanding? the player's place once the last score posted has arrived

---@return Online
function Online.new()
   return {state = "idle", timers = {}, wanted = {}}
end

---@param fields table<string, any> of the save
---@return Online online with what the save keeps for when there is no network
function Online.load(fields)
   local online = Online.new()
   online.list, online.unsent = Offline.load_list(fields), Offline.load_unsent(fields)
   return online
end

local machine

---@param identity Identity
---@param run Run
---@return table<string, any> message posts the run's score
local function post_of(identity, run)
   return {
      player = identity.id, letters = identity.letters, score = run.score,
      start_wave = run.start_wave, wave = run.wave, seconds = run.seconds,
   }
end

---Puts what the server doesn't know yet among the requests: the player's change and the unsent run.
---@param online Online
local function offer_waiting(online)
   local identity, wanted = State.identity, online.wanted
   for type in pairs(CHANGES) do wanted[type] = identity.waiting == type and Identity.change(identity) or nil end
   wanted.post = online.unsent and Identity.can_post(identity) and post_of(identity, online.unsent) or nil
end

---Sends the next request, or finishes when there is none.
---@param online Online
local function ask_next(online)
   offer_waiting(online)
   for _, type in ipairs(REQUEST_ORDER) do
      local message = online.wanted[type]
      if message then
         online.wanted[type] = nil
         online.asked = type
         online.timers = {answer = ONLINE.answer_duration}
         message.type, message.rules = type, Config.RULES_VERSION
         online.sent = message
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
         online.renewed = false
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
         if online.list then online.list.fresh = online.renewed end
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

---@class Answer
---@field list OnlineList? nil for a refusal
---@field refused string? the reason of a refusal
---@field removed boolean? true when it answers a removal

---@type table<string, fun(answer: Answer, fields: string[])> by a line's first field
local LINES = {
   entry = function(answer, fields)
      local entries = answer.list.entries
      local rank, letters, score = math.tointeger(fields[2]), fields[3], math.tointeger(fields[4])
      if rank and score and letters:match(ONLINE.letters_pattern) and #entries < ONLINE.entries then
         entries[#entries + 1] = {rank = rank, letters = letters, score = score}
      end
   end,
   own = function(answer, fields)
      local rank, score = math.tointeger(fields[2]), math.tointeger(fields[3])
      if rank and score then answer.list.own = {rank = rank, score = score} end
   end,
   removed = function(answer) answer.removed = true end,
}

---@param text string an answer, as the server's README describes it
---@return Answer? answer nil for a text that isn't one
local function read_answer(text)
   local answer
   for line in text:gmatch("[^\n]+") do
      local fields = split(line)
      if answer then
         if LINES[fields[1]] then LINES[fields[1]](answer, fields) end
      elseif fields[1] == "refused" and (fields[2] or "") ~= "" then
         return {refused = fields[2]}
      elseif fields[1] == "list" then
         answer = {list = {entries = {}}}
      else
         return nil
      end
   end
   return answer
end

---Forgets the unsent run once the server has taken or refused it, unless a better one came after it.
---@param online Online
local function settle_unsent(online)
   if not online.unsent or online.unsent.score > online.sent.score then return end
   online.unsent = nil
   Offline.save_unsent(nil)
end

---@param asked string the type of the request
---@param answer Answer
---@return boolean settled false when the server must be asked again later
local function settles(asked, answer)
   if answer.refused == "too-often" then return false end
   return asked ~= "remove" or answer.removed == true
end

---@param online Online
---@param text string
local function receive(online, text)
   if online.state ~= "asking" then return end
   local asked, sent, identity = assert(online.asked), assert(online.sent), State.identity
   local answer = read_answer(text)
   if not answer or not settles(asked, answer) then
      machine:send(online, "finish")
      return
   end
   if answer.list then
      online.list, online.renewed = answer.list, true
      Offline.keep_list(answer.list)
   end
   if answer.refused == "letters" and sent.letters then
      Identity.refuse_letters(identity, sent.letters)
   elseif asked == "post" and identity.waiting ~= "remove" then
      online.posted = answer.list and answer.list.own
      settle_unsent(online)
   end
   if CHANGES[asked] then Identity.settle(identity, sent) end
   ask_next(online)
end

---@param online Online
---@param type string
---@param message table<string, any> its fields, without the type and the rules version
local function want(online, type, message)
   online.wanted[type] = message
   machine:send(online, "connect")
end

---Asks the server for the list, unless it was asked a moment ago.
---Call it in every step that shows the list.
---@param online Online
---@param identity Identity
---@return boolean asked false when it was asked a moment ago
function Online.want_list(online, identity)
   if online.state ~= "idle" or Timers.active(online, "pause") then return false end
   want(online, "list", {player = identity.posting and identity.id or nil})
   return true
end

---@param online Online
---@return boolean
function Online.has_fresh_list(online)
   return online.list ~= nil and online.list.fresh
end

---Sends a run's score at once, or the unsent one when that is better. It's kept until the server takes it, or
---refuses it for good. Without letters that the server takes, it waits for them. Only for a player who agreed to post.
---@param online Online
---@param identity Identity
---@param run Run
function Online.post(online, identity, run)
   online.posted = nil
   if not online.unsent or run.score > online.unsent.score then
      online.unsent = run
      Offline.save_unsent(run)
   end
   if Identity.can_post(identity) then want(online, "post", post_of(identity, online.unsent)) end
end

---Turns posting off: forgets the score that hasn't gone out, and removes the player's entry.
---@param online Online
function Online.stop_posting(online)
   online.wanted, online.unsent = {}, nil
   Offline.save_unsent(nil)
   Identity.answer(State.identity, false)
   Online.send_change(online)
end

---Sends at once what the server doesn't know yet about the player.
---@param online Online
function Online.send_change(online)
   local identity = State.identity
   if identity.waiting then want(online, identity.waiting, Identity.change(identity)) end
end

---Tries again to send what is still waiting, once a pause is over. Call it in every step of a quiet screen.
---@param online Online
function Online.retry_change(online)
   if online.state == "idle" and not Timers.active(online, "pause") then Online.send_change(online) end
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

---@param list OnlineList
---@return OnlineStanding? own nil once the player stops posting, whatever the list says
local function own_place(list)
   local identity = State.identity
   return identity.posting and identity.waiting ~= "remove" and list.own or nil
end

---Draws the online top 10 in two columns, and the player's own rank under them when it's below 10.
---@param list OnlineList
---@param x number the first column's left side
---@param y number the first row's top
function Online.draw(list, x, y)
   local title = "Online top "..ONLINE.entries
   if not list.fresh then title = title..", as of "..Offline.date_text(list.date) end
   View.text(title, x, y - View.ROW_HEIGHT, gfx.COLOR_RED)
   local own = own_place(list)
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
