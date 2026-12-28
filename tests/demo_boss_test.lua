local DemoScene = require("tests.demo_scene")
local Game = require("tests.whole_game")
local H = require("tests.helper")
local equal, play, press = H.equal, Game.play, Game.press

---@param run fun(boss: Enemy) once the Boss has begun to fly in
local function with_boss_demo(run)
   DemoScene.with_fight(3, function() run(State.game.enemies[1]) end)
end

---Plays on until the High Scores show, and checks that the Boss's last pieces have faded by then.
local function watch_boss_burst()
   local burst, faintest = false, 1
   Game.play_until(function()
      local texts = Game.texts()
      if texts:find(Game.HIGH_SCORES_TEXT, 1, true) then return true end
      assert(not texts:find("Boss defeated!", 1, true), "a wave message")
      local pieces = H.matching(State.game.pieces, {kind = "boss"})
      if pieces[1] then burst, faintest = true, pieces[1].timers.life end
   end, 4)
   assert(burst, "the Boss didn't burst")
   assert(faintest < 0.1, "the burst is cut short")
end

return {
   ["the Boss flies in with about a seventh of its health"] = function()
      with_boss_demo(function(boss)
         equal(boss.kind, "B", "first Enemy")
         local share = boss.health / boss.max_health
         assert(share > 0.1 and share < 0.2, "share of its health: "..share)
      end)
   end,

   ["the Boss's destruction plays to its end, and the Demo ends then"] = function()
      with_boss_demo(function(boss)
         play(4)
         DemoScene.destroy_boss(boss)
         watch_boss_burst()
      end)
   end,

   ["it ends with the Boss's destruction when other Enemies are left"] = function()
      with_boss_demo(function(boss)
         play(4)
         H.place("p", "waiting", 20, 60).health = math.huge
         DemoScene.destroy_boss(boss)
         watch_boss_burst()
      end)
   end,

   ["the Boss's destruction plays to its end after the 25 seconds"] = function()
      with_boss_demo(function(boss)
         boss.health, State.game.player.health = math.huge, math.huge
         play(24.7)
         DemoScene.destroy_boss(boss)
         watch_boss_burst()
      end)
   end,

   ["the Boss's destruction plays to its end when the ship is destroyed with it"] = function()
      with_boss_demo(function(boss)
         play(4)
         DemoScene.destroy_boss(boss)
         DemoScene.lose_ship()
         watch_boss_burst()
      end)
   end,

   ["nothing of the Boss is left after its Demo: no Song, no smoke, no rushing sky"] = function()
      for name, leave in pairs({
         destruction = function() Game.play_until(function() return Game.shows(Game.HIGH_SCORES_TEXT) end, 4) end,
         press = function() press({button = true}) end,
      }) do
         with_boss_demo(function(boss)
            local calls = H.record_sounds(function()
               play(4)
               DemoScene.destroy_boss(boss)
               play(0.5)
               leave()
               play(0.1)
            end)
            equal(#calls, 0, "sounds and Songs that start or stop with the "..name)
            equal(State.sky.target_speed, 1, "speed of the sky after the "..name)
            equal(State.sky.speed, 1, "speed of the sky right after the "..name)
            for _, call in ipairs(H.record_draws(Game.draw)) do
               assert(call.call ~= "circ_fill", "smoke or a burst after the "..name)
            end
         end)
      end
   end,
}
