local H = require("tests.helper")
local Identity = require("src.identity")
local Leaderboard = require("src.leaderboard")
local Save = require("src.save")
local equal = H.equal

local FULL = {
   version = 2, scores = {500, 0, 0, 0, 0}, max_wave = 4, identity = {posting = false, waiting = "remove"},
}

---@param message string
---@return fun() raise fails as the engine does
local function raise(message)
   return function() error(message, 0) end
end

local LOCKED = {load = raise("neko.load: read: Permission denied (os error 13)")}
local FULL_DISK = {save = raise("neko.save: write: No space left on device (os error 28)")}

---@return string? path where the engine keeps the save, nil where it isn't known
local function save_path()
   local folder = os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") or "").."/.local/share"
   local path = folder.."/com.nekomata.check/save.json"
   local file = io.open(path)
   if file then file:close() end
   return file and path
end

return {
   ["a save that can't be written doesn't stop the game, and what it missed goes in with the next one"] = function()
      H.new_game()
      neko.save(FULL)
      H.with_patched(neko, FULL_DISK, function() Save.write({max_wave = 7}) end)
      equal(neko.load().max_wave, 4, "waves while the disk is full")
      Save.write({other = 1})
      equal(neko.load().max_wave, 7, "waves")
      equal(neko.load().other, 1, "the other field")
   end,

   ["a save that can't be read for a moment keeps every field"] = function()
      H.new_game()
      neko.save(FULL)
      H.with_patched(neko, LOCKED, function() Save.write({online_list = {rules = 2}}) end)
      equal(neko.load().scores[1], 500, "best score right after it")
      equal(neko.load().identity.waiting, "remove", "waiting removal right after it")
      Save.write({max_wave = 5})
      local saved = assert(neko.load())
      equal(saved.scores[1], 500, "best score")
      equal(saved.identity.waiting, "remove", "waiting removal")
      equal(saved.online_list.rules, 2, "the list that couldn't be saved before")
      equal(saved.max_wave, 5, "waves")
   end,

   ["a save that can't be read when the game starts is left alone until the next start"] = function()
      H.new_game()
      neko.save(FULL)
      H.with_patched(neko, LOCKED, function()
         local saved
         saved, State.save = Save.open()
         State.records, State.identity = Leaderboard.load(saved), Identity.load(saved)
      end)
      Leaderboard.add(State.records, 300)
      Identity.answer(State.identity, true)
      equal(neko.load().scores[1], 500, "best score")
      equal(neko.load().identity.waiting, "remove", "waiting removal")
      local saved
      saved, State.save = Save.open()
      Leaderboard.add(Leaderboard.load(saved), 700)
      equal(table.concat(neko.load().scores, ","), "700,500,0,0,0", "scores after the next start")
   end,

   ["a file with anything else in it starts a new save"] = function()
      H.new_game()
      neko.save({})
      local path = save_path()
      if not path then return end
      for _, damaged in ipairs({"", '{"max_wave":', "null", "5", "[1,2]", "\0\0\0\0", "\xff\xfe{}"}) do
         local file = assert(io.open(path, "wb"))
         file:write(damaged)
         file:close()
         local saved
         saved, State.save = Save.open()
         equal(next(saved), nil, "fields of a file with "..("%q"):format(damaged))
         Save.write({max_wave = 3})
         equal(neko.load().max_wave, 3, "waves after a file with "..("%q"):format(damaged))
      end
   end,

   ["each part of the save keeps its fields when another part writes"] = function()
      neko.save({version = 2, scores = {500, 0, 0, 0, 0}, max_wave = 4, other = {kept = "yes"}})
      Leaderboard.add(Leaderboard.load(Save.read()), 900)
      Save.write({another = 7})
      local saved = Save.read()
      equal(saved.other.kept, "yes", "a field that the leaderboard doesn't know")
      equal(saved.another, 7, "the written field")
      equal(table.concat(Leaderboard.load(Save.read()).scores, ","), "900,500,0,0,0", "scores")
      equal(Leaderboard.load(Save.read()).max_wave, 4, "waves")
   end,

   ["writing over a damaged save starts a new one"] = function()
      for _, damaged in ipairs({"text", 5, {1, 2}}) do
         neko.save({})
         H.with_patched(neko, {load = function() return damaged end}, function() Save.write({max_wave = 3}) end)
         equal(Save.read().max_wave, 3, "a save that is "..type(damaged))
      end
      H.with_patched(neko, {load = raise("load: parse: EOF while parsing a value")}, function()
         Save.write({max_wave = 5})
      end)
      equal(Save.read().max_wave, 5, "a save that isn't JSON")
   end,
}
