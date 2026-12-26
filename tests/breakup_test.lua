local Bullet = require("src.bullet")
local Combat = require("src.combat")
local Config = require("src.config")
local GamePlay = require("src.scenes.game_play")
local SlowMotion = require("src.slow_motion")
local H = require("tests.helper")
local equal, step = H.equal, H.step

local FLASH_STEPS, PIECE_STEPS = 3, 24

---@param kind string
---@return DrawCall[] draws of any part of this kind's sprite
local function draws_of(kind)
   return H.matching(H.record_draws(GamePlay.draw), {sprite = kind})
end

---@param kind string
---@param x number?
---@param y number?
---@return table enemy one hit away from its death
local function weak(kind, x, y)
   local e = H.place(kind, "waiting", x or 60, y or 100)
   e.health = 1
   return e
end

---@param e table
local function shoot(e)
   Bullet.spawn(e.x, e.y, "normal", "player")
   step(1)
end

---@param kind string
---@param pieces integer
---@param what string
local function assert_breaks(kind, pieces, what)
   equal(#draws_of(kind), 1, what..", flash")
   step(FLASH_STEPS)
   equal(#draws_of(kind), pieces, what..", pieces")
end

return {
   ["a killed enemy flashes white for 3 steps, then leaves 4 fading pieces for 0.4 seconds"] = function()
      H.new_game()
      shoot(weak("p"))
      for i = 1, FLASH_STEPS do
         local draws = draws_of("p")
         equal(#draws, 1, "sprites in step "..i)
         equal(draws[1].image, "silhouette", "sheet in step "..i)
         equal(draws[1].color, gfx.COLOR_WHITE, "color in step "..i)
         step(1)
      end
      local alpha = 1
      for i = 1, PIECE_STEPS do
         local draws = draws_of("p")
         equal(#draws, 4, "pieces in step "..i)
         for _, piece in ipairs(draws) do assert(piece.alpha < alpha, "too solid in step "..i) end
         alpha = draws[1].alpha
         step(1)
      end
      assert(alpha < 0.1, "they vanish at alpha "..alpha)
      equal(#draws_of("p"), 0, "pieces left")
   end,

   ["every enemy but the boss breaks up, and elites into 16 pieces"] = function()
      local expected = {p = 4, k = 4, r = 4, a = 4, treasure = 4, P = 16, K = 16, R = 16, A = 16, B = 0}
      for kind in pairs(Config.ENEMIES) do
         local game = H.new_game()
         Combat.kill_enemy(game, weak(kind))
         step(1 + FLASH_STEPS)
         equal(#draws_of(kind), expected[kind], kind)
      end
   end,

   ["a kill by a shockwave leaves pieces"] = function()
      H.new_game()
      weak("k")
      Combat.shockwave(60, 100, 40, {only_enemies = true})
      step(1)
      assert_breaks("k", 4, "a Diver")
   end,

   ["an enemy that touches the ship leaves pieces"] = function()
      local game = H.new_game()
      local e = weak("K", game.player.x, game.player.y)
      step(1)
      equal(e.dead, true)
      assert_breaks("K", 16, "an Elite Diver")
   end,

   ["an enemy that touches the shield leaves pieces"] = function()
      local game = H.new_game()
      H.arm(game, {"shield"})
      step(1)
      local e = weak("k", game.player.x, game.player.y - 18)
      step(1)
      equal(e.dead, true)
      equal(game.player.health, 3, "health")
      assert_breaks("k", 4, "a Diver")
   end,

   ["the pieces start where the sprite was, then drift apart and turn"] = function()
      H.new_game()
      shoot(weak("p", 60, 100))
      step(FLASH_STEPS)
      local corners = {["52,92"] = true, ["60,92"] = true, ["52,100"] = true, ["60,100"] = true}
      local first = draws_of("p")
      for _, piece in ipairs(first) do
         local corner = string.format("%d,%d", piece.x, piece.y)
         assert(corners[corner], "a piece at "..corner)
         corners[corner] = nil
         equal(piece.sx - 96, piece.x - 52 + piece.frame * 16, "the piece's place in the sprite, x")
         equal(piece.sy, piece.y - 92, "the piece's place in the sprite, y")
         equal(piece.rotation, 0, "turned")
      end
      step(PIECE_STEPS - 1)
      for i, piece in ipairs(draws_of("p")) do
         assert(math.abs(piece.x - 56) > math.abs(first[i].x - 56), "piece "..i.." didn't drift out sideways")
         assert(math.abs(piece.y - 96) > math.abs(first[i].y - 96), "piece "..i.." didn't drift out up or down")
         assert(piece.rotation ~= 0, "piece "..i.." didn't turn")
      end
   end,

   ["pieces slow down with the enemies"] = function()
      local game = H.new_game()
      shoot(weak("p"))
      step(FLASH_STEPS)
      SlowMotion.trigger(game, "charged_impact")
      step(PIECE_STEPS)
      equal(#draws_of("p"), 4, "pieces after their normal time")
      step(PIECE_STEPS)
      equal(#draws_of("p"), 0, "pieces left")
   end,

   ["pieces hit nothing and can't be hit"] = function()
      local game = H.new_game()
      local p = game.player
      shoot(weak("p", p.x, p.y - 40))
      step(FLASH_STEPS)
      p.x = 60
      local score, combo = game.score, game.combo
      for _, piece in ipairs(game.pieces) do piece.x, piece.y = p.x, p.y end
      local shot = Bullet.spawn(p.x, p.y, "normal", "player")
      step(5)
      equal(p.health, 3, "health")
      equal(shot.dead, nil, "the shot")
      equal(game.score, score, "score")
      equal(game.combo, combo, "combo")
      equal(#draws_of("p"), 4, "pieces")
   end,

   ["a wave ends in the step of its last kill, with the pieces still to come"] = function()
      local game = H.new_game()
      game.spawn_queue, game.formation_ready = {}, true
      shoot(weak("p"))
      equal(game.state, "transition")
      assert_breaks("p", 4, "a Shooter")
   end,
}
