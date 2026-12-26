local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local GameOver = require("src.scenes.game_over")
local GamePlay = require("src.scenes.game_play")
local Player = require("src.player")
local Powerup = require("src.powerup")
local Title = require("src.scenes.title")
local Vfx = require("src.vfx")
local View = require("src.view")
local H = require("tests.helper")
local equal, step = H.equal, H.step

local SHAKE_FRAMES = 9
local SHIELD_RADIUS = 14

---@param a {x: number, y: number}
---@param b {x: number, y: number}
---@param what string
local function assert_same_place(a, b, what)
   equal(a.x, b.x, what.." x")
   equal(a.y, b.y, what.." y")
end

---@param calls DrawCall[]
---@return DrawCall[]
local function texts_of(calls)
   local texts = {}
   for _, call in ipairs(calls) do
      if call.text then texts[#texts + 1] = call end
   end
   return texts
end

---@param game table
---@param x integer
---@param y integer
local function set_shake(game, x, y)
   Vfx.shake(8)
   game.shake.x, game.shake.y = x, y
end

---@param p table
---@return number top of the first bar drawn
local function heat_bar_top(p)
   local top
   H.with_patched(View, {
      rect_fill = function(_, y) top = top or y end,
      circ_fill = function() end,
      dot = function() end,
   }, function() Player.draw_fx(p) end)
   return top
end

---@param fields table<string, any>
---@return number[] alphas of the only such thing drawn, step by step until it is gone
local function alphas_until_gone(fields)
   local alphas = {}
   for _ = 1, 120 do
      local draws = H.matching(H.record_draws(GamePlay.draw), fields)
      if #draws == 0 then return alphas end
      equal(#draws, 1, "drawn at once")
      alphas[#alphas + 1] = draws[1].alpha
      step(1)
   end
   error("still drawn after 120 steps", 2)
end

---@param alphas number[]
---@param what string
local function assert_fades_out(alphas, what)
   equal(alphas[1], 1, what.." at first")
   for i = 2, #alphas do assert(alphas[i] <= alphas[i - 1], what.." brightens at step "..i) end
   assert(alphas[#alphas] < 0.1, what.." vanishes at alpha "..alphas[#alphas])
end

return {
   ["a particle fades out"] = function()
      H.new_game()
      Vfx.particles(1, 160, 100, 0, 0, 0.5, gfx.COLOR_PINK)
      assert_fades_out(alphas_until_gone({call = "rect_fill", color = gfx.COLOR_PINK}), "a particle")
   end,

   ["a floating text fades out"] = function()
      H.new_game()
      Vfx.text(160, 100, "x7", gfx.COLOR_YELLOW)
      assert_fades_out(alphas_until_gone({text = "x7"}), "a text")
   end,

   ["a shockwave has a solid edge and an inside that fades as it grows"] = function()
      local game = H.new_game()
      Combat.shockwave(160, 100, 120, {only_enemies = true})
      local insides = {}
      for _ = 1, 120 do
         local draws = H.record_draws(GamePlay.draw)
         local edge = H.matching(draws, {call = "circ_ex", x = 160, y = 100})[1]
         if not edge then break end
         equal(edge.alpha, 1, "the edge")
         local inside = H.matching(draws, {call = "circ_fill", x = 160, y = 100})[1]
         equal(inside.r, edge.r, "the inside's radius")
         insides[#insides + 1] = inside.alpha
         step(1)
      end
      equal(#game.shockwaves, 0, "shockwaves left")
      H.near(insides[1], 0.42, "at first")
      H.near(insides[#insides], 0.13, "one step before the end")
      for i = 2, #insides do assert(insides[i] < insides[i - 1], "brightens at step "..i) end
   end,

   ["the shield is a faint bubble with a solid edge, and blinks before it runs out"] = function()
      local game = H.new_game()
      Powerup.apply(game, "shield")
      local shown, hidden = 0, 0
      while game.shield do
         local x, y = View.position(game.shield)
         local place = {x = math.floor(x), y = math.floor(y), r = SHIELD_RADIUS}
         local circles = H.matching(H.record_draws(GamePlay.draw), place)
         if #circles == 0 then
            hidden = hidden + 1
            assert(game.shield.timers.duration < 1, "it blinks too early")
         else
            shown = shown + 1
            equal(#circles, 2, "circles")
            equal(H.matching(circles, {call = "circ_fill"})[1].alpha, 0.16, "the inside")
            equal(H.matching(circles, {call = "circ_ex"})[1].alpha, 1, "the edge")
         end
         step(1)
      end
      assert(shown > 300, "it hardly shows")
      assert(hidden > 20, "it doesn't blink")
   end,

   ["ships, enemies and the cores of shots are solid"] = function()
      local game = H.new_game()
      local p = game.player
      Combat.shockwave(p.x, p.y, 120, {only_enemies = true})
      Powerup.apply(game, "shield")
      local kinds = {}
      for kind in pairs(Config.ENEMIES) do kinds[#kinds + 1] = kind end
      for i, kind in ipairs(kinds) do
         local e = H.place(kind, "still", i * 30, 60)
         e.timers.warning, e.timers.flash = i % 3 == 1 and 0.5 or 0, i % 3 == 2 and 0.1 or 0
      end
      local shots = {}
      for i, kind in ipairs({"normal", "charged", "rapid_fire", "piercing"}) do
         shots[#shots + 1] = Bullet.spawn(i * 30, 150, kind, "player")
         shots[#shots + 1] = Bullet.spawn(i * 30, 180, kind, "enemy")
      end

      local solid = H.matching(H.record_draws(GamePlay.draw), {alpha = 1})
      equal(#H.matching(solid, {sprite = "ship"}), 1, "solid ships")
      for _, kind in ipairs(kinds) do equal(#H.matching(solid, {sprite = kind}), 1, "solid enemies of kind "..kind) end
      for _, shot in ipairs(shots) do
         local core = H.matching(solid, {call = "circ_fill", x = shot.x, y = shot.y})[1]
         assert(core and core.r >= shot.size, "the core of a "..shot.kind.." shot of the "..shot.owner)
      end
   end,

   ["what every screen draws can be recorded"] = function()
      H.new_game()
      GameOver.enter()
      assert(#H.matching(H.record_draws(GameOver.draw), {text = "Game over"}) == 1, "game over")
      Title.enter()
      local draws = H.record_draws(Title.draw)
      equal(#H.matching(draws, {image = "logo"}), 1, "logos")
      equal(#H.matching(draws, {sprite = "p", frame = 0}), 2, "Shooters beside the logo")
   end,

   ["a shake moves the field and nothing around it"] = function()
      local game = H.new_game()
      game.state = "transition"
      game.wave_bonus, game.bonus_mult = 0, 1
      local still = H.record_draws(GamePlay.draw)
      set_shake(game, 5, -3)
      local shaken = H.record_draws(GamePlay.draw)
      local still_rects, still_texts = H.matching(still, {call = "rect_fill"}), texts_of(still)
      local rects, texts = H.matching(shaken, {call = "rect_fill"}), texts_of(shaken)

      equal(#rects, #still_rects, "rectangles")
      equal(#texts, #still_texts, "texts")
      local moved = 0
      for i, rect in ipairs(rects) do
         local still = still_rects[i]
         if rect.x ~= still.x or rect.y ~= still.y then
            moved = moved + 1
            assert(still.x >= 0 and still.x < 320 and still.y >= 0 and still.y < 240, "only things on the field move")
            assert_same_place(rect, {x = still.x + 5, y = still.y - 3}, "a thing on the field")
         end
      end
      assert(moved > 0, "the field stayed still")
      assert_same_place(rects[1], still_rects[1], "the field's background")
      for i, text in ipairs(texts) do assert_same_place(text, still_texts[i], "text "..i) end
   end,

   ["a shake fades out in 0.15 seconds"] = function()
      local game = H.new_game()
      Vfx.shake(100)
      for frame = 1, SHAKE_FRAMES - 1 do
         step(1)
         local reach = 100 * (1 - frame / SHAKE_FRAMES) + 0.5
         assert(math.abs(game.shake.x) <= reach and math.abs(game.shake.y) <= reach, "too far in frame "..frame)
      end
      step(1)
      equal(game.shake, nil)
   end,

   ["slow motion doesn't make a shake longer"] = function()
      local game = H.new_game()
      game.time_scale = {ship = 0, enemies = 0, shots = 0, effects = 0}
      Vfx.shake(8)
      for _ = 1, SHAKE_FRAMES do Vfx.update(game, 1 / 60) end
      equal(game.shake, nil)
   end,

   ["a new shake replaces the one before"] = function()
      local game = H.new_game()
      Vfx.shake(15)
      step(SHAKE_FRAMES - 1)
      Vfx.shake(2)
      equal(game.shake.strength, 2)
      step(SHAKE_FRAMES - 1)
      assert(game.shake, "it ended with the first one")
   end,

   ["the game over screen doesn't shake"] = function()
      local game = H.new_game()
      GameOver.enter()
      local still = texts_of(H.record_draws(GameOver.draw))
      set_shake(game, 5, -3)
      local texts = texts_of(H.record_draws(GameOver.draw))
      equal(#texts, #still, "texts")
      for i, text in ipairs(texts) do assert_same_place(text, still[i], "text "..i) end
   end,

   ["the whole shield shows, with the heat bar above it"] = function()
      for _, powerups in ipairs({{}, {"piercing"}, {"rapid_fire"}, {"piercing", "rapid_fire"}}) do
         local game = H.new_game()
         H.arm(game, powerups)
         Powerup.apply(game, "shield")
         local p = game.player
         p.heat = 50
         assert(p.y + SHIELD_RADIUS <= Config.FIELD.bottom, "the shield is cut off")
         equal(heat_bar_top(p), p.y - 18, "top of the heat bar")
      end
   end,
}
