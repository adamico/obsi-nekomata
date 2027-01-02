-- Who can hit whom, and what happens when they do.
local Config = require("src.config")
local AchievementRules = require("src.achievement_rules")
local Audio = require("src.audio")
local Breakup = require("src.breakup")
local Bullet = require("src.bullet")
local Enemy = require("src.enemy")
local Player = require("src.player")
local Powerup = require("src.powerup")
local Score = require("src.score")
local SlowMotion = require("src.slow_motion")
local Timers = require("src.timers")
local Vfx = require("src.vfx")
local View = require("src.view")
local Wreck = require("src.wreck")

local Combat = {}

local FLASH_DURATION = 8 / 60
local SHOCKWAVES, FIELD = Config.SHOCKWAVES, Config.FIELD

local function overlap(a, b)
   return util.vec_dist_sq(a, b) <= (a.size + b.size) ^ 2
end

-- `options.spared` lists targets the shockwave must not hit, such as the one that
-- caused it. `options.only_enemies` makes it harmless to the ship and its shield.
function Combat.shockwave(x, y, radius, options)
   options = options or {}
   local hit = {}
   for _, target in ipairs(options.spared or {}) do hit[target] = true end
   local shockwaves = State.game.shockwaves
   shockwaves[#shockwaves + 1] = {
      x = x, y = y, size = 0, max_size = radius, color = options.color or gfx.COLOR_YELLOW,
      only_enemies = options.only_enemies,
      hit = hit, kills = 0,
   }
end

-- Takes health off anything with health and timers. Returns true if it landed.
local function damage(target, amount, invincible_duration)
   if Timers.active(target, "invincible") then return false end
   target.health -= amount
   target.timers.flash = FLASH_DURATION
   target.timers.invincible = invincible_duration
   return true
end

local function splash(bullet, spared)
   if not bullet.splash_radius then return end
   Combat.shockwave(
      bullet.x, bullet.y, bullet.splash_radius, {spared = spared, only_enemies = bullet.owner == "player"}
   )
end

local function destroy_bullet(game, bullet)
   if bullet.dead then return end
   bullet.dead = true
   Score.multi_kill(game, bullet.kills, bullet.kill_x)
   Vfx.particles(3, bullet.x, bullet.y, 180, 180, math.random(4, 8) / 60, gfx.COLOR_WHITE)
end

-- Explodes and pierces as the bullet's kind says, after hitting `target`.
local function spend_bullet(game, bullet, target)
   splash(bullet, {target})
   if bullet.pierce < 1 then
      destroy_bullet(game, bullet)
   else
      bullet.pierce -= 1
   end
end

local function shatter(e, shards)
   for i = 0, shards - 1 do
      local shard = Bullet.spawn(e.x, e.y, "piercing", "player")
      local angle = i / shards * 2 * math.pi
      local speed = Config.BULLETS.piercing.speed
      shard.volley = nil -- nobody aimed it: only its hits count for the combo
      shard.vx, shard.vy = math.cos(angle) * speed, math.sin(angle) * speed
   end
end

---@param game table
---@param e table
local function break_up(game, e)
   local config = Enemy.config(e)
   if config.kind == "boss" then
      Wreck.start(game, e.kind, Enemy.frame(e), e.x, e.y)
      return
   end
   Breakup.start(config.elite and "elite" or "enemy", e.kind, Enemy.frame(e), e.x, e.y)
end

---@param game Game
---@param e Enemy
---@param sound string|nil in place of its death sound
function Combat.kill_enemy(game, e, sound)
   local config = Enemy.config(e)
   e.dead = true
   AchievementRules.destroy_enemy(game, e.kind)
   Score.reward(game, e.x, e.y, config.score)
   break_up(game, e)
   Audio.play(sound or config.death_sound, e.x)
   if config.kind == "boss" then
      Vfx.particles(20, e.x, e.y, 360, 360, 0.5, gfx.COLOR_WHITE)
      Combat.shockwave(e.x, e.y, SHOCKWAVES.boss_death)
      SlowMotion.trigger(game, "boss_death")
      Audio.stop_music()
      return
   end
   if config.shards then shatter(e, config.shards) end
   e.drop = Powerup.maybe_drop(e.x, e.y, e.drop_chance)
end

---@param e table
---@return boolean
local function is_boss_half_beaten(e)
   return Enemy.config(e).kind == "boss" and e.health <= e.max_health * Config.BOSS_FRANTIC_SHARE
end

local function damage_enemy(game, e, amount)
   if not damage(e, amount, Config.ENEMY.invincible_duration) then return end
   if e.health <= 0 then
      Combat.kill_enemy(game, e)
   else
      Audio.play("hit", e.x)
      if is_boss_half_beaten(e) then Audio.move_song("boss", "frantic") end
   end
end

function Combat.hit_player(game, amount)
   local p = game.player
   if not Player.is_vulnerable(p) then return false end
   damage(p, amount, Config.PLAYER.invincible_duration)
   AchievementRules.hurt_ship(game)
   if p.health > 0 then Audio.play("player_hit", p.x) end
   Vfx.shake(8)
   SlowMotion.trigger(game, "player_hit")
   Combat.shockwave(p.x, p.y, SHOCKWAVES.player_hit, {color = gfx.COLOR_RED, spared = {p}})
   if p.health <= 0 then
      Player.destroy(p)
      Vfx.sparks(5, p.x, p.y, 120, 25 / 60)
   end
   return true
end

local function hit_shield(game, amount)
   local shield = game.shield
   if not damage(shield, amount, Config.ENEMY.invincible_duration) then return end
   if shield.health > 0 then
      Audio.play("hit", shield.x)
      return
   end
   Audio.play("shield_break", shield.x)
   Vfx.sparks(5, shield.x, shield.y, 120, 25 / 60)
   game.shield = nil
end

local function reflect(game, e, bullet)
   local split = Enemy.config(e).split
   damage_enemy(game, e, bullet.damage)
   Audio.play("reflect", e.x)
   Vfx.shake(2)
   local y = e.y + e.size / (split and 1 or 2) + bullet.size
   if split then
      Bullet.spawn(e.x - split.offset, y, bullet.kind, "enemy").vx = -split.speed
      Bullet.spawn(e.x + split.offset, y, bullet.kind, "enemy").vx = split.speed
   else
      Bullet.spawn(e.x, y, bullet.kind, "enemy")
   end
end

local function absorb(game, e, bullet)
   if Enemy.store_bullet(e, Config.BULLETS[bullet.kind].stored_as) then
      e.timers.flash = FLASH_DURATION / 2
      Audio.play("absorb", e.x)
      return
   end
   -- one bullet too many: it bursts, whatever health it had left
   Combat.kill_enemy(game, e, Enemy.config(e).burst_sound)
   Combat.shockwave(e.x, e.y, SHOCKWAVES.absorber_burst)
end

local function hit_foe(game, e, bullet)
   local is_boss = Enemy.config(e).kind == "boss"
   bullet.hit[e] = true
   AchievementRules.hit(game)
   Score.hit(game, e.x, e.y)
   if not is_boss then
      bullet.kills += 1
      bullet.kill_x = bullet.kill_x or game.player.x
   end
   damage_enemy(game, e, bullet.damage)
   if is_boss then Vfx.shake(4) end
   spend_bullet(game, bullet, e)
end

local function slow_on_impact(game, bullet)
   if bullet.kind == "charged" then SlowMotion.trigger(game, "charged_impact") end
end

-- A bullet hits each enemy once, however long it takes to pass through. One that
-- reaches an enemy still invincible from the last hit flies on until it can hurt
-- it: the shots of a volley can arrive less than that apart.
local function player_bullet_hits(game, bullet)
   -- reflectors and absorbers stop a bullet before anything behind them is considered
   local foe
   for _, e in ipairs(game.enemies) do
      if not e.dead and not bullet.hit[e] and overlap(bullet, e) then
         local kind = Enemy.config(e).kind
         if kind == "reflector" or kind == "absorber" then
            AchievementRules.hit(game)
            slow_on_impact(game, bullet)
            local react = kind == "reflector" and reflect or absorb
            react(game, e, bullet)
            destroy_bullet(game, bullet)
            return
         end
         if not Timers.active(e, "invincible") then foe = foe or e end
      end
   end
   if not foe then return end
   slow_on_impact(game, bullet)
   hit_foe(game, foe, bullet)
end

-- A player's bullet has left the field. Every shot of a volley is in the air long
-- before the first one gets here.
local function count_miss(game, bullet)
   local volley = bullet.volley
   if not volley or next(bullet.hit) then return end
   volley.missed += 1
   if volley.missed < volley.fired then return end
   AchievementRules.miss(game, volley, bullet.kind)
   Score.break_combo(game)
end

local function enemy_bullet_hits(game, bullet)
   local shield = Powerup.raised_shield(game)
   if shield and overlap(bullet, shield) then
      -- the shield takes all of it: nothing goes through or splashes the ship inside
      hit_shield(game, bullet.damage)
      splash(bullet, {shield, game.player})
      destroy_bullet(game, bullet)
   elseif overlap(bullet, game.player) and Combat.hit_player(game, bullet.damage) then
      destroy_bullet(game, bullet)
   end
end

function Combat.update_bullets(game)
   -- bullets spawned by a hit wait for the next step
   for i = 1, #game.bullets do
      local bullet = game.bullets[i]
      if bullet.y < -bullet.size then
         if bullet.owner == "player" then count_miss(game, bullet) end
         destroy_bullet(game, bullet)
      elseif bullet.y > FIELD.bottom + bullet.size then
         splash(bullet)
         bullet.dead = true
      elseif bullet.x < -bullet.size or bullet.x > FIELD.right + bullet.size then
         destroy_bullet(game, bullet)
      elseif bullet.owner == "player" then
         player_bullet_hits(game, bullet)
      else
         enemy_bullet_hits(game, bullet)
      end
   end
end

-- Any enemy that touches the ship or its shield hurts it and dies.
function Combat.update_contacts(game)
   for _, e in ipairs(game.enemies) do
      if not e.dead then
         local shield = Powerup.raised_shield(game)
         if shield and overlap(e, shield) then
            hit_shield(game, Config.ENEMY.contact_damage)
            e.dead = true
         elseif overlap(e, game.player) and Combat.hit_player(game, Config.ENEMY.contact_damage) then
            e.dead = true
         end
         if e.dead then
            break_up(game, e)
            Vfx.particles(3, e.x, e.y, 180, 180, 8 / 60, gfx.COLOR_WHITE)
         end
      end
   end
end

---@param game table
---@param wave table
local function grow(game, wave)
   wave.size += SHOCKWAVES.growth * game.time_scale.effects
   wave.dead = wave.size >= wave.max_size
end

-- A shockwave hits each thing it reaches once, friend or foe.
function Combat.update_shockwaves(game)
   for i = 1, #game.shockwaves do
      local wave = game.shockwaves[i]
      grow(game, wave)
      local function reaches(target)
         if wave.hit[target] or not overlap(wave, target) then return false end
         wave.hit[target] = true
         return true
      end
      for _, e in ipairs(game.enemies) do
         if not e.dead and reaches(e) then
            wave.kills += 1
            damage_enemy(game, e, 1)
         end
      end
      if not wave.only_enemies then
         local shield = Powerup.raised_shield(game)
         if shield and reaches(shield) then
            wave.hit[game.player] = true -- the shield takes the whole hit
            hit_shield(game, 1)
         end
         if reaches(game.player) then Combat.hit_player(game, 1) end
      end
      if wave.dead then Score.multi_kill(game, wave.kills, wave.x) end
   end
end

---Pays the multi-kills of the shots still in flight, before the field is cleared of them.
---@param game table
function Combat.pay_shots_in_flight(game)
   for _, bullet in ipairs(game.bullets) do
      if not bullet.dead then Score.multi_kill(game, bullet.kills, bullet.kill_x) end
   end
end

---Lets the shockwaves run out without hitting anything.
---@param game table
function Combat.spend_shockwaves(game)
   for _, wave in ipairs(game.shockwaves) do grow(game, wave) end
end

---@param game table
function Combat.draw_shockwaves(game)
   for _, wave in ipairs(game.shockwaves) do
      local alpha = util.lerp(SHOCKWAVES.first_alpha, SHOCKWAVES.last_alpha, wave.size / wave.max_size)
      View.circ_fill(wave.x, wave.y, wave.size, wave.color, alpha)
      View.circ(wave.x, wave.y, wave.size, wave.color)
   end
end

return Combat
