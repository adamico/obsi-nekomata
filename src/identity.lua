local Config = require("src.config")
local Save = require("src.save")

local Identity = {}

local ID_BYTES = 16

---@class Identity who the player is online. Saved in the field `identity`
---@field posting boolean? the answer about posting scores, nil until the player gives one
---@field letters string? the three letters the player signs with
---@field id string? 32 hexadecimal digits that work as a password, set once the player agrees to post
---@field refused string? the last letters that the server refused
---@field waiting "letters"|"remove"|nil what the server doesn't know yet: other letters, or that the entry must go

---@param fields table<string, any> of the save
---@return Identity
function Identity.load(fields)
   local saved = fields.identity
   if type(saved) ~= "table" then return {} end
   local function text(value, pattern)
      return type(value) == "string" and value:match(pattern) or nil
   end
   local id = text(saved.id, "^"..("[0-9a-f]"):rep(2 * ID_BYTES).."$")
   local posting = saved.posting
   if type(posting) ~= "boolean" or posting and not id then posting = nil end
   local letters = text(saved.letters, Config.ONLINE.letters_pattern)
   local waiting = saved.waiting
   if not id or not (waiting == "remove" or waiting == "letters" and posting and letters) then waiting = nil end
   local refused = text(saved.refused, Config.ONLINE.letters_pattern)
   return {posting = posting, letters = letters, id = id, refused = refused, waiting = waiting}
end

---@param identity Identity
local function save(identity)
   Save.write({identity = identity})
end

---@return string bytes
local function random_bytes()
   local file = io and io.open("/dev/urandom", "rb")
   local bytes = file and file:read(ID_BYTES)
   if file then file:close() end
   if bytes and #bytes == ID_BYTES then return bytes end
   return string.pack("<i8d", math.random(0), neko.elapsed + os.time())
end

---@return string
local function new_id()
   return (random_bytes():gsub(".", function(byte) return string.format("%02x", byte:byte()) end))
end

---@param identity Identity
---@return boolean whether the player's letters are ones that the server refuses
function Identity.has_refused_letters(identity)
   return identity.letters ~= nil and identity.letters == identity.refused
end

---@param identity Identity
---@return boolean whether a score can go out: the player agreed, and has letters that aren't refused
function Identity.can_post(identity)
   return identity.posting == true and identity.letters ~= nil and not Identity.has_refused_letters(identity)
end

---Notes letters that the server refused.
---@param identity Identity
---@param letters string
function Identity.refuse_letters(identity, letters)
   identity.refused = letters
   if identity.waiting == "letters" and identity.letters == letters then identity.waiting = nil end
   save(identity)
end

---Keeps the player's answer about posting scores. A no makes the removal of their entry wait for the server,
---and a later yes doesn't call that off.
---@param identity Identity
---@param posting boolean
function Identity.answer(identity, posting)
   identity.posting = posting
   if posting then
      identity.id = identity.id or new_id()
   elseif identity.id then
      identity.waiting = "remove"
   end
   save(identity)
end

---Keeps the player's letters. Other letters than before wait until the server has them, unless the entry must go.
---@param identity Identity
---@param letters string
function Identity.sign(identity, letters)
   if identity.letters and identity.letters ~= letters then identity.waiting = identity.waiting or "letters" end
   identity.letters = letters
   save(identity)
end

---@param identity Identity
---@return table<string, any> message tells the server what is waiting
function Identity.change(identity)
   return {player = identity.id, letters = identity.waiting == "letters" and identity.letters or nil}
end

---Notes that the server took a change, unless the player made another one since it was sent.
---@param identity Identity
---@param sent table<string, any> the message with the change
function Identity.settle(identity, sent)
   if sent.type ~= identity.waiting or sent.letters and sent.letters ~= identity.letters then return end
   identity.waiting = nil
   save(identity)
end

return Identity
