local Attract = require("src.attract")
local Bullet = require("src.bullet")
local Config = require("src.config")
local Game = require("tests.whole_game")
local H = require("tests.helper")
local Network = require("tests.scripted_network")
local Player = require("src.player")

local DemoScene = {}

---Leaves the title of a new game alone until the Demo has just started. It's the only act of the loop here.
---@param run fun()
---@param seed integer? of the random numbers
---@param saved table<string, any>?
function DemoScene.with_demo(run, seed, saved)
   H.with_patched(Attract, {ACTS = {demo = Attract.ACTS.demo}}, function()
      Network.with(function()
         math.randomseed(seed or 70)
         Game.start(saved)
         Game.play(20.1)
         run()
      end)
   end)
end

---Does the same with a single fight, which every Demo shows.
---@param fight integer its place in Config.DEMO.fights
---@param run fun()
---@param seed integer?
function DemoScene.with_fight(fight, run, seed)
   H.with_patched(Config.DEMO, {fights = {Config.DEMO.fights[fight]}}, function()
      DemoScene.with_demo(run, seed)
   end)
end

function DemoScene.wait_for_ship()
   Game.play_until(function() return Player.is_in_play(State.game.player) end, 5)
end

function DemoScene.lose_ship()
   DemoScene.wait_for_ship()
   H.doom_ship(State.game)
   Game.play(0)
end

---@param boss Enemy
function DemoScene.destroy_boss(boss)
   DemoScene.wait_for_ship()
   boss.health, boss.timers.invincible = 1, 0
   Bullet.spawn(boss.x, boss.y, "normal", "player")
   Game.play(0)
   assert(boss.dead, "the Boss is still there")
end

return DemoScene
