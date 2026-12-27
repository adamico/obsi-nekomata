local Save = {}

local DAMAGE = {"load: parse:", "valid UTF-8"}

---@class SaveLink how the game and its save get along
---@field readable boolean false when the save couldn't be read as the game started
---@field unsaved table<string, any> fields that couldn't be written yet

---@param message any an error of neko.load
---@return boolean damaged true for a file that holds no save, false for one that can't be read now
local function is_damage(message)
   for _, sign in ipairs(DAMAGE) do
      if tostring(message):find(sign, 1, true) then return true end
   end
   return false
end

---@return table<string, any> fields empty for a save that is missing, damaged or can't be read
---@return boolean readable false when it can't be read, though there may be a good one
function Save.read()
   local loaded, saved = pcall(neko.load)
   if not loaded then return {}, is_damage(saved) end
   return type(saved) == "table" and #saved == 0 and saved or {}, true
end

---@return table<string, any> fields of the save, as the game starts
---@return SaveLink link
function Save.open()
   local fields, readable = Save.read()
   return fields, {readable = readable, unsaved = {}}
end

---Writes these fields and leaves the others as they are. What can't be written waits for the next time.
---@param fields table<string, any>
function Save.write(fields)
   local link = State.save
   for name, value in pairs(fields) do link.unsaved[name] = value end
   local saved, readable = Save.read()
   if not (link.readable and readable) then return end
   for name, value in pairs(link.unsaved) do saved[name] = value end
   if pcall(neko.save, saved) then link.unsaved = {} end
end

return Save
