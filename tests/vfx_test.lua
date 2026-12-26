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

---@param x number
---@param y number
---@return DrawCall[] translucent circles centred there, in drawing order
local function light_at(x, y)
   local circles = H.matching(H.record_draws(GamePlay.draw), {
      call = "circ_fill", x = math.floor(x), y = math.floor(y),
   })
   local light = {}
   for _, circle in ipairs(circles) do
      if circle.alpha < 1 then light[#light + 1] = circle end
   end
   return light
end

---@param x number
---@param y number
---@return DrawCall? widest translucent circle centred there
local function halo_at(x, y)
   local widest
   for _, circle in ipairs(light_at(x, y)) do
      if not widest or circle.r > widest.r then widest = circle end
   end
   return widest
end

return {
   ["every shot has a halo under a solid core"] = function()
      local halos = {
         {kind = "normal", owner = "player", r = 8, color = gfx.COLOR_BLUE},
         {kind = "rapid_fire", owner = "player", r = 7, color = gfx.COLOR_BLUE},
         {kind = "piercing", owner = "player", r = 7.5, color = gfx.COLOR_BLUE},
         {kind = "charged", owner = "player", r = 18, color = gfx.COLOR_BLUE},
         {kind = "normal", owner = "enemy", r = 8, color = gfx.COLOR_RED},
         {kind = "charged", owner = "enemy", r = 18, color = gfx.COLOR_ORANGE},
      }
      H.new_game()
      for i, halo in ipairs(halos) do Bullet.spawn(i * 6 + 100, 100, halo.kind, halo.owner) end
      local draws = H.record_draws(GamePlay.draw)
      local first_core, last_light = math.huge, 0
      for i, halo in ipairs(halos) do
         local what = halo.kind.." shot of the "..halo.owner
         local widest = halo_at(i * 6 + 100, 100)
         assert(widest, "no halo around a "..what)
         equal(widest.r, halo.r, "radius for a "..what)
         equal(widest.color, halo.color, "color for a "..what)
      end
      for i, draw in ipairs(draws) do
         if draw.call == "circ_fill" and draw.y == 100 then
            if draw.alpha == 1 then first_core = math.min(first_core, i) else last_light = i end
         end
      end
      assert(last_light < first_core, "light covers a core")
      assert(halo_at(124, 100).alpha > halo_at(106, 100).alpha, "a Charged Shot's halo isn't stronger")
   end,

   ["the light of shots is under Enemies, powerups and the ship, and their cores are over them"] = function()
      local game = H.new_game()
      local p = game.player
      H.place("p", "still", p.x, p.y)
      Powerup.spawn(p.x, p.y, "piercing")
      local shot_y = p.y - 3
      for _, owner in ipairs({"player", "enemy"}) do
         for _, kind in ipairs({"normal", "charged", "rapid_fire", "piercing"}) do
            game.bullets = {}
            Bullet.spawn(p.x, shot_y, kind, owner)
            local first_thing, last_thing, last_light, core = math.huge, 0, 0, 0
            local colors = {[gfx.COLOR_BLUE] = true, [gfx.COLOR_RED] = true, [gfx.COLOR_ORANGE] = true}
            for i, draw in ipairs(H.record_draws(GamePlay.draw)) do
               local over_field = draw.x and draw.x >= 0 and draw.x < Config.FIELD.width
               if draw.sprite and over_field then
                  first_thing, last_thing = math.min(first_thing, i), math.max(last_thing, i)
               elseif draw.call == "circ_fill" and draw.alpha < 1 and colors[draw.color] then
                  last_light = i
               elseif draw.call == "circ_fill" and draw.alpha == 1 and draw.y == shot_y and core == 0 then
                  core = i
               end
            end
            local what = kind.." shot of the "..owner
            assert(last_light > 0, "no light around a "..what)
            assert(last_light < first_thing, "the light covers something, for a "..what)
            assert(core > last_thing, "something covers the core of a "..what)
         end
      end
   end,

   ["only the player's shots leave a trail, along their own direction"] = function()
      local directions = {{0, -180}, {90, -120}, {-120, -90}}
      for _, kind in ipairs({"normal", "charged", "rapid_fire", "piercing"}) do
         for _, direction in ipairs(directions) do
            for _, owner in ipairs({"player", "enemy"}) do
               H.new_game()
               local shot = Bullet.spawn(160, 100, kind, owner)
               shot.vx, shot.vy = direction[1], direction[2]
               local trail = {}
               for _, circle in ipairs(H.matching(H.record_draws(GamePlay.draw), {call = "circ_fill"})) do
                  if circle.x ~= 160 or circle.y ~= 100 then trail[#trail + 1] = circle end
               end
               local what = kind.." shot of the "..owner
               equal(#trail, owner == "enemy" and 0 or kind == "charged" and 7 or 5, "trail of a "..what)
               for i, circle in ipairs(trail) do
                  local dx, dy = 160 - circle.x, 100 - circle.y
                  assert(dx * shot.vx + dy * shot.vy > 0, "it isn't behind a "..what)
                  local off_line = math.abs(dx * shot.vy - dy * shot.vx) / util.vec_dist({x = 0, y = 0}, {x = shot.vx, y = shot.vy})
                  assert(off_line <= 1.5, "it leaves the path of a "..what)
                  assert(circle.alpha < 1, "it is solid behind a "..what)
                  assert(circle.r < shot.size, "it is wider than a "..what)
                  if i > 1 then assert(circle.r > trail[i - 1].r, "it doesn't shrink behind a "..what) end
               end
            end
         end
      end
   end,

   ["the Charge's halo grows with it and blinks red before a Burnout"] = function()
      local game = H.new_game()
      local p = game.player
      repeat step(1, true) until p.state == "charging"
      local halos, reds, blues_after_red = {}, 0, 0
      while p.state ~= "burnout" do
         local warned = p.state == "charged" and p.timers.burnout <= 0.5
         local draws = H.record_draws(GamePlay.draw)
         local core = H.matching(draws, {call = "circ_fill", alpha = 1})[1]
         local halo = halo_at(core.x, core.y)
         equal(core.x, math.floor((View.position(p))), "the halo's x")
         equal(halo.color, core.color, "the halo's color")
         if halo.color == gfx.COLOR_RED then
            assert(warned, "it is red too early")
            reds = reds + 1
         elseif reds > 0 then
            blues_after_red = blues_after_red + 1
         end
         halos[#halos + 1] = halo
         step(1, true)
      end
      H.near(halos[1].r, 6, "radius at first")
      equal(halos[#halos].r, 18, "radius when complete")
      for i = 2, #halos do
         assert(halos[i].r >= halos[i - 1].r and halos[i].alpha >= halos[i - 1].alpha, "it shrinks at step "..i)
      end
      assert(reds > 5 and blues_after_red > 5, "it doesn't blink red")
   end,

   ["powerups and the Treasure bob with their glow, but not where they are hit"] = function()
      local game = H.new_game()
      game.time_scale = {ship = 0, enemies = 0, shots = 0, effects = 0}
      Powerup.spawn(100, 120, "piercing")
      H.place("treasure", "still", 220, 60)
      for _, thing in ipairs({
         {sprite = "piercing", x = 100, y = 120, reach = 1.5}, {sprite = "treasure", x = 220, y = 60, reach = 1},
      }) do
         local highest, lowest = math.huge, -math.huge
         for frame = 0, 120 do
            State.time = frame / 60
            local draws = H.record_draws(GamePlay.draw)
            local sprite = H.matching(draws, {sprite = thing.sprite, alpha = 1})[1]
            local center_y = sprite.y + sprite.h / 2
            assert(halo_at(thing.x, center_y), "the glow left the "..thing.sprite.." at frame "..frame)
            highest, lowest = math.min(highest, center_y), math.max(lowest, center_y)
         end
         assert(lowest > highest, thing.sprite.." stays still")
         assert(highest >= math.floor(thing.y - thing.reach), thing.sprite.." rises too far")
         assert(lowest <= math.floor(thing.y + thing.reach), thing.sprite.." sinks too far")
      end
      equal(game.powerups[1].y, 120, "the powerup's place")
      equal(game.enemies[1].y, 60, "the Treasure's place")
   end,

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
            local on_field = still.x >= 0 and still.x < 320 and still.y >= 0 and still.y < 240
            assert(on_field or still.w == 1, "only stars and things on the field move")
            assert_same_place(rect, {x = still.x + 5, y = still.y - 3}, "a star or a thing on the field")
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
