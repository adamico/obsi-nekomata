local Config = require("src.config")
local H = require("tests.helper")
local Title = require("src.scenes.title")
local View = require("src.view")
local equal = H.equal

return {
   ["the title shows the game's version in the bottom right corner of the screen"] = function()
      H.new_game()
      Title.enter()
      local call = assert(H.find_text(Title, "v"..Config.VERSION), "no version")
      local screen = View.SCREEN
      local right, bottom = screen.x + screen.w, screen.y + screen.h
      equal(call.x + View.text_width(call.text), right - 4, "right edge")
      equal(call.y + View.FONT_HEIGHT, bottom - 4, "bottom edge")
   end,
}
