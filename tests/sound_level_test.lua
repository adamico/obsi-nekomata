local Audio = require("src.audio")
local Config = require("src.config")
local H = require("tests.helper")
local equal, near = H.equal, H.near

---@param db number
---@return number
local function gain(db) return 10 ^ (db / 20) end

---@param folder string
---@return string[] names of its files, without the instruments of the Songs
local function file_names(folder)
   local names = {}
   for path in assert(io.popen("ls "..folder)):lines() do
      local name = assert(path:match("^(.+)%.lua$"), path)
      if not name:match("^song_") then names[#names + 1] = name end
   end
   return names
end

---@param name string
---@param step integer|nil
---@return number volume that a sound effect starts at
local function volume_of(name, step)
   local volume
   H.with_patched(synth, {sfx = function(instrument)
      volume = instrument.volume
      return 0
   end}, function() Audio.play(name, nil, step) end)
   return volume
end

---@param name string a Song or a Jingle
---@return table<string, table> instruments that it is compiled with
local function instruments_of(name)
   local instruments
   H.with_patched(song, {compile = function(data)
      instruments = data.instruments
      return 0
   end}, function() Audio.compile(name) end)
   return instruments
end

---@return table<string, number> level in dB of each name, its trim included
local function levels()
   local all = {}
   for _, group in pairs(Config.SOUND_GROUPS) do
      for _, name in ipairs(group.names) do
         equal(all[name], nil, "another group of "..name)
         all[name] = group.level + (group.trims and group.trims[name] or 0)
      end
   end
   return all
end

return {
   ["every sound, Song and Jingle is in one group, and every name in a group has a file"] = function()
      local left = levels()
      for _, folder in ipairs({"instruments", "songs"}) do
         for _, name in ipairs(file_names(folder)) do
            assert(left[name], name.." is in no group")
            left[name] = nil
         end
      end
      equal(next(left), nil, "a name without a file")
   end,

   ["a sound starts at the volume of its file and the level of its group, at any pitch"] = function()
      local all = levels()
      for _, name in ipairs(file_names("instruments")) do
         for step = 1, 2 do
            H.new_game()
            local volume = volume_of(name, step)
            near(volume, require("instruments."..name).volume * gain(all[name]), name)
            assert(volume <= 1, name.." is over full volume: "..volume)
         end
      end
   end,

   ["a Song has the level of its group, and its trim, in all its instruments"] = function()
      local all = levels()
      for _, name in ipairs(file_names("songs")) do
         local compiled = instruments_of(name)
         for key, instrument in pairs(require("songs."..name).instruments) do
            near(compiled[key].volume, instrument.volume * gain(all[name]), name.." "..key)
            equal(compiled[key].parts, instrument.parts, name.." "..key.." parts")
         end
      end
   end,
}
