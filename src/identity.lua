local Save = require("src.save")

local Identity = {}

local ID_BYTES = 16

---@class Identity who the player is online. Saved in the field `identity`
---@field posting boolean? the answer about posting scores, nil until the player gives one
---@field letters string? the three letters the player signs with
---@field id string? 32 hexadecimal digits that work as a password, set once the player agrees to post

---@return Identity
function Identity.load()
   local saved = Save.read().identity
   if type(saved) ~= "table" then return {} end
   local function text(value, pattern)
      return type(value) == "string" and value:match(pattern) or nil
   end
   local id = text(saved.id, "^"..("[0-9a-f]"):rep(2 * ID_BYTES).."$")
   local posting = saved.posting
   if type(posting) ~= "boolean" or posting and not id then posting = nil end
   return {posting = posting, letters = text(saved.letters, "^[A-Z][A-Z][A-Z]$"), id = id}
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

---Keeps the player's answer about posting scores.
---@param identity Identity
---@param posting boolean
function Identity.answer(identity, posting)
   identity.posting = posting
   if posting then identity.id = identity.id or new_id() end
   save(identity)
end

---@param identity Identity
---@param letters string
function Identity.sign(identity, letters)
   identity.letters = letters
   save(identity)
end

return Identity
