local Audio = require("src.audio")
local Config = require("src.config")
local Fsm = require("src.fsm")
local Input = require("src.input")
local Online = require("src.online")
local Stars = require("src.stars")
local Timers = require("src.timers")

local Attract = {}

---@class Act a scene of the Attract Mode that comes before the High Scores
---@field enter fun()
---@field update fun(dt: number): boolean plays one step, the sky included, and returns false once the act is over
---@field draw fun()
---@field leave fun() stops what the act has running, when it is over or a press ends it

---@type string[] keys of Attract.ACTS, which are states too
local TURNS = {"tutorial", "demo"}

---@type table<string, Act> a turn without an act is skipped
Attract.ACTS = {
   tutorial = require("src.scenes.tutorial"),
   demo = require("src.scenes.demo"),
}

---@class AttractMode the loop that plays while nobody presses anything
---@field state "title"|"tutorial"|"demo"|"high_scores"
---@field timers {title: number?, high_scores: number?} title runs until the title gives way to the loop
---@field turn integer the place in TURNS of the act that comes next. A press starts again from the first
---@field tutorial TutorialProgress? while the Tutorial shows
---@field list_settled boolean whether the online list was fresh or asked for since the last press
---@field demo DemoMemory? of the last Demo, from the first one on

---@return AttractMode
function Attract.new()
   return {state = "title", timers = {}, turn = 1, list_settled = false}
end

---@param from string the state that ends
local function end_act(from)
   if Attract.ACTS[from] then Attract.ACTS[from].leave() end
   Stars.calm(State.sky)
end

local function enter_act(attract)
   Attract.ACTS[attract.state].enter()
end

local machine = Fsm.new(
   "show_tutorial:title>tutorial,show_demo:title>demo,show_high_scores:title|tutorial|demo>high_scores,"
      .."show_title:*>title",
   {
      tutorial = enter_act,
      demo = enter_act,
      high_scores = function(attract, from)
         end_act(from)
         attract.timers.high_scores = Config.ATTRACT.high_scores_duration
      end,
      title = function(attract, from)
         end_act(from)
         Audio.restore()
         attract.timers = {}
         State.next_scene = "title"
      end,
   }
)

---@param attract AttractMode
---@return string event that leads to the next act, or to the High Scores when there is none
local function take_turn(attract)
   for _ = 1, #TURNS do
      local name = TURNS[attract.turn]
      attract.turn = attract.turn % #TURNS + 1
      if Attract.ACTS[name] then return "show_"..name end
   end
   return "show_high_scores"
end

---Starts the title's countdown again, and leaves what comes next as it is.
---@param attract AttractMode
function Attract.count_down(attract)
   attract.timers.title = Config.ATTRACT.title_duration
end

---@param attract AttractMode
local function begin_again(attract)
   attract.turn, attract.list_settled = 1, false
   Attract.count_down(attract)
end

---Counts down to the Attract Mode. Call it in every step of the title.
---@param attract AttractMode
---@param dt number
---@param busy boolean whether the player is in the middle of something
function Attract.wait(attract, dt, busy)
   if busy or Input.any(State.input.pressed) then
      begin_again(attract)
   else
      Timers.update(attract, dt, function() State.next_scene = "attract" end)
   end
end

---Leaves out every sound but the title Song until the title comes back.
---@param attract AttractMode
function Attract.enter(attract)
   Audio.cut_to_title()
   machine:send(attract, take_turn(attract))
end

---@param attract AttractMode
---@param dt number
function Attract.update(attract, dt)
   local act = Attract.ACTS[attract.state]
   if act then
      if not act.update(dt) then machine:send(attract, "show_high_scores") end
   else
      Stars.update(State.sky, dt)
      Timers.update(attract, dt, function() machine:send(attract, "show_title") end)
   end
   if Input.any(State.input.pressed) then
      begin_again(attract)
      machine:send(attract, "show_title")
   elseif not attract.list_settled then
      attract.list_settled = Online.has_fresh_list(State.online) or Online.want_list(State.online, State.identity)
   end
end

return Attract
