local H = require("tests.helper")
local Leaderboard = require("src.leaderboard")
local Save = require("src.save")
local equal = H.equal

return {
   ["each part of the save keeps its fields when another part writes"] = function()
      neko.save({version = 2, scores = {500, 0, 0, 0, 0}, max_wave = 4, other = {kept = "yes"}})
      Leaderboard.add(Leaderboard.load(), 900)
      Save.write({another = 7})
      local saved = Save.read()
      equal(saved.other.kept, "yes", "a field that the leaderboard doesn't know")
      equal(saved.another, 7, "the written field")
      equal(table.concat(Leaderboard.load().scores, ","), "900,500,0,0,0", "scores")
      equal(Leaderboard.load().max_wave, 4, "waves")
   end,

   ["writing over a damaged save starts a new one"] = function()
      for _, damaged in ipairs({"text", 5, {1, 2}}) do
         neko.save({})
         H.with_patched(neko, {load = function() return damaged end}, function() Save.write({max_wave = 3}) end)
         equal(Save.read().max_wave, 3, "a save that is "..type(damaged))
      end
      H.with_patched(neko, {load = function() error("load: parse", 0) end}, function() Save.write({max_wave = 5}) end)
      equal(Save.read().max_wave, 5, "a save that isn't JSON")
   end,
}
