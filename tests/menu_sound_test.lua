local Audio = require("src.audio")
local GameOver = require("src.scenes.game_over")
local H = require("tests.helper")
local Title = require("src.scenes.title")
local equal = H.equal

---@param scene table
---@param ... string names in State.input.pressed, of buttons and keys that go down in one step
---@return string names of the sounds that start, oldest first, separated by spaces
local function sounds_of(scene, ...)
   State.input.pressed = {}
   for _, name in ipairs({...}) do State.input.pressed[name] = true end
   local calls = H.record_sounds(function()
      scene.update(0.1)
      Audio.update(0.1)
   end)
   for _, made in ipairs(calls) do equal(made.pan, nil, "pan of "..(made.name or made.call)) end
   return H.sound_names(calls)
end

---@param max_wave integer
local function open_title(max_wave)
   H.new_game()
   State.records.max_wave = max_wave
   Title.enter()
end

return {
   ["moving in the title's menu makes a sound only when something changes"] = function()
      open_title(2)
      equal(sounds_of(Title), "", "no key")
      equal(sounds_of(Title, "up"), "", "up on the first line")
      equal(sounds_of(Title, "down"), "menu_move", "down")
      equal(sounds_of(Title, "down"), "menu_move", "down again")
      equal(sounds_of(Title, "down"), "", "down on the last line")
      equal(sounds_of(Title, "up"), "menu_move", "up")
      equal(sounds_of(Title, "up"), "menu_move", "up again")
      equal(sounds_of(Title, "left"), "", "left at Wave 1")
      equal(sounds_of(Title, "right"), "menu_move", "right")
      equal(sounds_of(Title, "right"), "", "right at the last unlocked Wave")
      equal(sounds_of(Title, "left"), "menu_move", "left")
      equal(sounds_of(Title, "left", "down"), "menu_move", "two keys, one change")
   end,

   ["starting a run from the title and opening the posting panel confirm"] = function()
      open_title(1)
      equal(sounds_of(Title, "button"), "menu_confirm")
      open_title(1)
      equal(sounds_of(Title, "down"), "menu_move")
      equal(sounds_of(Title, "button"), "menu_confirm", "on the high scores")
   end,

   ["the game over screen confirms both ways out, once it takes the button"] = function()
      for _, name in ipairs({"button", "up"}) do
         H.new_game()
         GameOver.enter()
         equal(sounds_of(GameOver, name), "", name.." too early")
         for _ = 1, 10 do sounds_of(GameOver) end
         equal(sounds_of(GameOver, name), "menu_confirm", name)
      end
   end,
}
