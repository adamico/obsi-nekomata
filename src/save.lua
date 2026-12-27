local Save = {}

---@return table<string, any> fields empty for a save that is missing or can't be read
function Save.read()
   local readable, saved = pcall(neko.load)
   if not readable or type(saved) ~= "table" or #saved > 0 then return {} end
   return saved
end

---Writes these fields and leaves the others as they are.
---@param fields table<string, any>
function Save.write(fields)
   local saved = Save.read()
   for name, value in pairs(fields) do saved[name] = value end
   neko.save(saved)
end

return Save
