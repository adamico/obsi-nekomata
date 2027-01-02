-- Balance and layout. Distances are field pixels, speeds are pixels per second
-- and durations are seconds. An entity's `size` is the radius of its hitbox, and its
-- x and y are the hitbox's centre.
local Config = {}

Config.GAME_ID = "com.kc00l.obsi"
Config.VERSION = "1.3.0"
Config.RULES_VERSION = 2

---@class OnlineConfig
---@field server string the leaderboard server's address, without the game id
---@field entries integer
---@field answer_duration number seconds the server has to connect and answer
---@field pause_duration number seconds between two connections
---@field column_width integer
---@field letters_pattern string what a player's letters match
Config.ONLINE = {
   server = "wss://leaderboard.nekomata-engine.workers.dev",
   entries = 10,
   answer_duration = 15,
   pause_duration = 30,
   column_width = 104,
   letters_pattern = "^[A-Z][A-Z][A-Z]$",
}

---@class AttractConfig
---@field title_duration number seconds without a press until the title gives way
---@field high_scores_duration number
Config.ATTRACT = {title_duration = 20, high_scores_duration = 8}

---@type {left: {x: number, y: number}, right: {x: number, y: number}} the Shooters beside the title's logo
Config.TITLE_SHOOTERS = {left = {x = 84, y = 40}, right = {x = 236, y = 40}}

---@type number width and height of the area around each of them that takes a tap
Config.SHOOTER_TAP_SIZE = 32

---@type SecretCodeSign[][] each opens the Boss Message
Config.SECRET_CODES = {
   {"up", "up", "down", "down", "left", "right", "left", "right", "button"},
   {"left_shooter", "right_shooter", "left_shooter", "right_shooter"},
}

---@class SpokenWord
---@field text string
---@field at number seconds from the start of the voice

---@class FlickerConfig
---@field rate number pictures a second
---@field lowest_alpha number
---@field slip_every integer one picture in this many slips sideways
---@field slip integer pixels

---@class BossMessageConfig
---@field static_duration number
---@field voice_duration number
---@field hold_duration number seconds that the whole phrase stays
---@field phrase SpokenWord[][] by line
---@field breath {from: number, to: number, glow: number} seconds of the voice, and the share of the glow
---@field typing_speed number letters a second
---@field text_y number of the first line
---@field line_height number
---@field boss {y: number, scale: integer}
---@field glow BossGlow
---@field glow_fade number seconds that the glow takes to calm down after a word begins
---@field flicker FlickerConfig
---@field noise {rows: integer, alpha: number, static_alpha: number} dashes that stand out of the picture
---@field scanline_alpha number
---@field tint_alpha number how much dark blue covers the black behind the picture
---@field band {height: number, speed: number, alpha: number} the pale band that rolls down
Config.BOSS_MESSAGE = {
   static_duration = 0.5, voice_duration = 3, hold_duration = 2,
   phrase = {
      {{text = "All", at = 0}, {text = "your", at = 0.28}, {text = "base", at = 0.525}},
      {{text = "are", at = 1.525}, {text = "belong", at = 1.7}, {text = "to", at = 2.3}, {text = "us", at = 2.55}},
   },
   breath = {from = 0.95, to = 1.5, glow = 0.3},
   typing_speed = 30, text_y = 172, line_height = 26,
   boss = {y = 88, scale = 2},
   glow = {first_radius = 20, last_radius = 40, first_alpha = 0.15, last_alpha = 0.6}, glow_fade = 0.35,
   flicker = {rate = 12, lowest_alpha = 0.8, slip_every = 9, slip = 2},
   noise = {rows = 40, alpha = 0.06, static_alpha = 0.3},
   scanline_alpha = 0.3, tint_alpha = 0.4,
   band = {height = 36, speed = 50, alpha = 0.05},
}

---@class PressConfig presses of the button, evenly spaced
---@field at number seconds since the step began
---@field held number seconds that each one lasts
---@field count integer
---@field interval number? seconds from one press to the next

---@class TargetConfig
---@field kind string a key of Config.ENEMIES
---@field x number
---@field y number
---@field entry string its Entry Style

---@class TutorialStep
---@field caption string
---@field detail string
---@field duration number
---@field press PressConfig
---@field targets TargetConfig[] what flies in as the step begins

---@class TutorialConfig
---@field start_x number where the ship starts
---@field start_dir integer -1 for left, 1 for right
---@field steps TutorialStep[]
Config.TUTORIAL = {
   start_x = 40, start_dir = 1,
   steps = {
      {
         caption = "Tap", detail = "turns the ship around and fires", duration = 4.6,
         press = {at = 1.2, held = 0.1, count = 3, interval = 1},
         targets = {
            {kind = "p", x = 236, y = 120, entry = "from_right"},
            {kind = "p", x = 236, y = 142, entry = "from_right"},
            {kind = "p", x = 86, y = 142, entry = "from_left"},
         },
      },
      {
         caption = "Hold, then let go", detail = "slows the ship and fires a Charged Shot", duration = 5,
         press = {at = 1.2, held = 1.4, count = 1},
         targets = {
            {kind = "p", x = 224, y = 120, entry = "from_right"},
            {kind = "p", x = 248, y = 120, entry = "from_right"},
            {kind = "p", x = 272, y = 120, entry = "from_right"},
            {kind = "p", x = 224, y = 142, entry = "from_right"},
            {kind = "p", x = 248, y = 142, entry = "from_right"},
            {kind = "p", x = 272, y = 142, entry = "from_right"},
         },
      },
      {
         caption = "Too many Taps", detail = "fill the bar and burn out the cannons", duration = 5,
         press = {at = 1.6, held = 5 / 60, count = 11, interval = 10 / 60},
         targets = {
            {kind = "p", x = 215, y = 108, entry = "from_right"},
            {kind = "p", x = 240, y = 108, entry = "from_right"},
            {kind = "k", x = 215, y = 130, entry = "from_right"},
            {kind = "k", x = 240, y = 130, entry = "from_right"},
            {kind = "k", x = 215, y = 152, entry = "from_right"},
            {kind = "k", x = 240, y = 152, entry = "from_right"},
         },
      },
   },
}

---@class DemoFight
---@field wave integer
---@field boss_health number? the share of its health that the Boss starts with

---@class DemoConfig
---@field duration number seconds from the first Enemy that flies in, at most
---@field fights DemoFight[] one for each Demo in turn
---@field powerups string[] what the ship can start with
Config.DEMO = {
   duration = 25,
   fights = {{wave = 5}, {wave = 8}, {wave = 10, boss_health = 0.15}},
   powerups = {"rapid_fire", "piercing", "shield"},
}

---@class BotConfig how the bot of the Demo plays
---@field reaction_time number seconds from what it sees to what it does about it
---@field tap_duration number seconds that it presses for a Tap
---@field foresight number seconds that it thinks ahead, from what it sees
---@field alarm_time number seconds before a hit when it looks for a safe moment to turn away
---@field urgent_time number seconds before a hit when it does whatever gives it more time
---@field calm_time {tap: number, hold: number} seconds without a hit that it wants after a Tap or in a Hold
---@field safety_margin number pixels that it wants between the ship and what flies past
---@field tap_heat number the most Heat with which it still Taps at an Enemy
---@field patience number seconds that it waits for an Enemy to come in line, rather than start a Hold
---@field aim_interval number seconds between the moments within `patience` that it looks at
---@field longest_hold number seconds
Config.BOT = {
   reaction_time = 12 / 60, tap_duration = 5 / 60,
   foresight = 1.6, alarm_time = 0.65, urgent_time = 0.25, calm_time = {tap = 0.8, hold = 1.35}, safety_margin = 2,
   tap_heat = 55, patience = 0.4, aim_interval = 5 / 60, longest_hold = 1.9,
}

Config.SCREEN = {width = 480, height = 244}

-- The playfield. Everything but src/view.lua works in its coordinates, from
-- (0, 0) at the top left to (right, bottom).
local FIELD = {width = 320, height = 240}
FIELD.right, FIELD.bottom = FIELD.width - 1, FIELD.height - 1
FIELD.center_x = FIELD.width // 2
Config.FIELD = FIELD

---@class StarLayer
---@field count integer
---@field speed number
---@field height integer
---@field alpha number
---@field shade "dim"|"bright"|"white" "white" stays the same in every Cycle

---@class TwinkleConfig
---@field every integer one star in this many twinkles
---@field lowest number the share of its alpha that a star dims to
---@field speeds number[] radians per second

---@class RushConfig
---@field speed number times the normal one
---@field build_up number seconds to reach that speed
---@field calm_down number seconds to leave it
---@field streak number how far stars stretch, in seconds of the added speed
---@field streak_alpha number share of the star's alpha

---@class SkyConfig
---@field top_alpha number how much dark blue covers the black at the top of the screen
---@field bottom_alpha number
---@field band_height integer
---@field twinkle TwinkleConfig
---@field rush RushConfig
---@field color_fade number seconds that a new Cycle's color takes to fade in
---@field layers StarLayer[] from the farthest to the nearest
Config.SKY = {
   top_alpha = 0.22, bottom_alpha = 0.64, band_height = 10,
   twinkle = {every = 10, lowest = 0.35, speeds = {2, 3, 4}},
   rush = {speed = 8, build_up = 0.5, calm_down = 1, streak = 0.045, streak_alpha = 0.45},
   color_fade = 1.5,
   layers = {
      {count = 76, speed = 5, height = 1, alpha = 0.45, shade = "dim"},
      {count = 54, speed = 12, height = 1, alpha = 0.7, shade = "dim"},
      {count = 38, speed = 22, height = 1, alpha = 0.6, shade = "bright"},
      {count = 22, speed = 38, height = 2, alpha = 0.8, shade = "bright"},
      {count = 12, speed = 60, height = 2, alpha = 0.75, shade = "white"},
   },
}

-- Where enemies line up and how they get there. Row and column count from 0.
Config.FORMATION = {
   x = 40, y = 42,
   spacing_x = 24, spacing_y = 22,
   columns = 11,
   minion_rows = {4, 5}, -- first and last row the boss's minions fly to
   sway_range = 4,
   sway_speed = 2, -- radians per second
   entry_margin = 10, -- how far outside the field enemies start
   -- by entry style; "center" is for the boss's minions, which start from the boss
   fly_in_speeds = {from_top = 270, from_left = 600, from_right = 600, random = 600, center = 300},
}

Config.WAVES_PER_CYCLE = 10 -- the last one is the boss. Waves keep counting up in the next cycle
Config.TREASURE_DELAY = 30
Config.TRANSITION_DURATION = 2
Config.FIREWORK_INTERVAL = 0.2

Config.PLAYER = {
   y = FIELD.bottom - 20,
   size = 5,
   health = 3,
   entry_duration = 0.5,
   exit_duration = 0.5,
   pacifist_duration = 0.5,
   hold_delay = 9 / 60, -- a press this long is a Hold, a shorter one a quick Tap
   charge_duration = 1,
   burnout_duration = 1,
   burnout_warning = 0.5,
   cooldown_duration = 1,
   morph_frame_duration = 8 / 60, -- how long each frame of a change of shape shows
   invincible_duration = 2,
   lean_shift = 1,
   lean_duration = 0.12,
   recoil_duration = 0.12,
}

---@class BurstSize
---@field radius number at its widest
---@field duration number

---@class DoubleBurst
---@field outer_burst BurstSize
---@field inner_burst BurstSize

---@class ShipDestructionConfig: DoubleBurst from the last hit to the game over screen
---@field duration number seconds, not slowed by slow motion
Config.SHIP_DESTRUCTION = {
   duration = 1.1,
   outer_burst = {radius = 34, duration = 0.29}, inner_burst = {radius = 22, duration = 0.37},
}

---@class FlameConfig
---@field root_y integer where it starts, below the ship's centre and inside the hull
---@field root_length integer how much of it the hull hides
---@field lengths table<string, integer> how far it comes out in each way of flying
---@field flicker_steps integer how many lengths it flickers between, one pixel apart
---@field flicker_rate number changes of length per second
---@field half_width integer pixels on each side of the middle one
---@field taper number how much half width is left, times the share of the length left
---@field first_alpha number of the glow, where it starts
---@field last_alpha number of the glow, at its tip
---@field core_alpha number of the bright middle, where it starts
---@field core_share number how much of the length has a bright middle
Config.FLAME = {
   root_y = 2, root_length = 4,
   lengths = {normal = 6, hold = 3, burnout = 11},
   flicker_steps = 3, flicker_rate = 30,
   half_width = 2, taper = 2.4,
   first_alpha = 0.85, last_alpha = 0.35,
   core_alpha = 0.9, core_share = 0.6,
}

---@class ArrivalConfig the lights that close in on the ship while it enters
---@field lights integer
---@field light_size integer
---@field rings integer how many distances the lights start at
---@field first_distance number of the nearest ring, at first
---@field ring_gap number
---@field turn number radians that the lights turn around the ship on their way
---@field first_alpha number of the lights, which end solid
---@field glow {first_radius: number, last_radius: number, alpha: number} alpha is the highest, halfway
Config.ARRIVAL = {
   lights = 16, light_size = 2,
   rings = 4, first_distance = 18, ring_gap = 6,
   turn = 1.5, first_alpha = 0.3,
   glow = {first_radius = 6, last_radius = 16, alpha = 0.5},
}

-- accel is the number of seconds taken to reach the speed.
Config.SPEEDS = {
   normal = {speed = 150, accel = 10 / 60},
   charging = {speed = 30, accel = 20 / 60},
   burnout = {speed = 300, accel = 5 / 60},
}

-- `flash` is the size of the muzzle flash, and `stored_as` how many shots it counts
-- as inside an absorber.
Config.BULLETS = {
   normal = {speed = 180, size = 3, damage = 1, pierce = 0, stored_as = 1, flash = 3, recoil = 1, sound = "shot"},
   charged = {
      speed = 120, size = 6, damage = 2, pierce = 0, stored_as = 2, splash_radius = 40,
      flash = 8, recoil = 3, sound = "charged_shot",
   },
   rapid_fire = {
      speed = 180, size = 2, damage = 1, pierce = 0, stored_as = 1, flash = 3, recoil = 1, sound = "rapid_shot",
   },
   piercing = {
      speed = 240, size = 2.5, damage = 1, pierce = 2, stored_as = 1, flash = 4, recoil = 1, sound = "pierce_shot",
   },
}

-- What keeps the player from tapping as fast as they can: at `limit` the ship burns
-- out. Heat fades by `cooling` a second, and its bar blinks from `warning` on.

---@class HeatConfig
---@field per_tap number
---@field cooling number a second
---@field warning number from where the bar blinks and the Cue sounds
---@field rearm number below which the Cue can sound again
---@field limit number

---@type HeatConfig
Config.HEAT = {per_tap = 15, cooling = 36, warning = 75, rearm = 50, limit = 100}

-- A combo ends `combo_duration` seconds after its last hit, or on a miss.
-- A combo of two or more pays `combo_payout` a hit when it ends, or `record_payout`
-- if it is the run's best. Several kills with one shot or shockwave pay `multi_kill`
-- each. Clearing a wave pays a point for each second left of `seconds`, times the
-- wave, times `mult` of the first tier whose time, `base` plus `per_wave` seconds for
-- each wave, isn't up.
Config.SCORE = {
   combo_duration = 2,
   combo_payout = 10,
   record_payout = 100,
   multi_kill = 50,
   wave_bonus = {
      seconds = 200,
      tiers = {{mult = 3, base = 10, per_wave = 1.5}, {mult = 2, base = 15, per_wave = 2}},
   },
}

-- Shockwaves grow by `growth` a second up to the radius of what caused them.
Config.SHOCKWAVES = {
   growth = 240, player_hit = 40, absorber_burst = 40, boss_death = 120,
   first_alpha = 0.42, last_alpha = 0.12,
}

---@type table<string, number> the share of its life that each kind of effect spends fading out
Config.FADES = {particle = 2 / 3, text = 1 / 2}

---@class Glow
---@field radius number
---@field alpha number

---@type {circles: integer, strength: number} each circle of a glow has its alpha * strength / circles
Config.GLOW = {circles = 5, strength = 1.6}

---@type {first_radius: number, last_radius: number, alpha: number} alpha is that of a complete Charge
Config.CHARGE_GLOW = {first_radius = 6, last_radius = 18, alpha = 0.5}

---@type number radians per second
Config.BOB_SPEED = 5

---@class BobbingGlow: Glow
---@field pulse number how far the radius swings around `radius`
---@field bob number how far the thing and its glow swing up and down

---@type table<string, BobbingGlow>
Config.BOBBING_GLOWS = {
   powerup = {radius = 14, alpha = 0.25, pulse = 2, bob = 1.5},
   treasure = {radius = 16, alpha = 0.35, pulse = 0, bob = 1},
}

---@class Trail
---@field circles integer
---@field interval number seconds of flight between two circles

---@type table<string, Glow> by kind of shot
Config.SHOT_GLOWS = {
   normal = {radius = 8, alpha = 0.3},
   charged = {radius = 18, alpha = 0.45},
   rapid_fire = {radius = 7, alpha = 0.3},
   piercing = {radius = 7.5, alpha = 0.3},
}

---@class TrailFade
---@field alpha number right behind the shot
---@field radius_steps integer how many circles after the last one the radius would reach 0
---@field alpha_steps integer how many circles after the last one the alpha would reach 0
Config.TRAIL_FADE = {alpha = 0.45, radius_steps = 2, alpha_steps = 1}

---@type table<string, Trail> by kind of the player's shot
Config.SHOT_TRAILS = {
   normal = {circles = 5, interval = 0.014},
   charged = {circles = 7, interval = 0.022},
   rapid_fire = {circles = 5, interval = 0.014},
   piercing = {circles = 5, interval = 0.014},
}

---@class BreakupConfig
---@field parts integer how many pieces in a row, and how many rows
---@field duration number seconds until the pieces are gone
---@field speed number how fast they drift outwards
---@field flash number? seconds of white before the sprite breaks

---@type table<string, BreakupConfig>
Config.BREAKUPS = {
   enemy = {parts = 2, duration = 0.4, speed = 60, flash = 3 / 60},
   elite = {parts = 4, duration = 0.4, speed = 75, flash = 3 / 60},
   boss = {parts = 8, duration = 1.1, speed = 110},
   ship = {parts = 3, duration = 0.8, speed = 75},
}

---@class ExplosionConfig
---@field interval number seconds between two of them
---@field reach number how far from the wreck's centre they are, at most
---@field min_radius number
---@field max_radius number
---@field duration number

---@class WreckConfig: DoubleBurst the beaten Boss, from its death to its final burst
---@field duration number
---@field alpha number
---@field flash_period number seconds between two pale flashes, at least a third
---@field explosion ExplosionConfig the small ones
---@field shake number pixels
Config.WRECK = {
   duration = 1, alpha = 0.85, flash_period = 0.35,
   explosion = {interval = 0.08, reach = 24, min_radius = 8, max_radius = 16, duration = 0.3},
   outer_burst = {radius = 70, duration = 0.45}, inner_burst = {radius = 46, duration = 0.7},
   shake = 8,
}

---@class BurstConfig a disc of light that grows and fades, with a brighter core
---@field first_share number of its radius that it starts with
---@field alpha number at first
---@field core_share number of the radius
---@field core_alpha number
Config.BURST = {first_share = 0.35, alpha = 0.5, core_share = 0.6, core_alpha = 0.4}

---@class PiecesConfig what the pieces of every break-up share
---@field alpha number at first
---@field speed_spread number the largest share of the speed added or taken away
---@field scatter number the largest speed added in any direction
---@field spin number the fastest turn, in radians per second
Config.PIECES = {alpha = 0.9, speed_spread = 0.4, scatter = 10, spin = 4}

---@class Shudder
---@field reach integer how many pixels the Boss moves down
---@field interval number seconds between two moves
---@field duration number
---@field period number seconds from one shudder to the next

---@type number the share of its health at which the Boss Song turns frantic
Config.BOSS_FRANTIC_SHARE = 1 / 2

---@class BossStage
---@field from number the least share of its health
---@field pulse_speed number radians per second
---@field smoke_interval number? seconds between two puffs
---@field orange_share number? how many of the puffs are orange
---@field shudder Shudder?

---@type BossStage[] how a Boss shows its damage, from the healthiest
Config.BOSS_STAGES = {
   {from = 2 / 3, pulse_speed = 4},
   {from = 1 / 3, pulse_speed = 4, smoke_interval = 0.12, orange_share = 0},
   {
      from = 0, pulse_speed = 9, smoke_interval = 0.04, orange_share = 1 / 3,
      shudder = {reach = 1, interval = 0.05, duration = 0.3, period = 1.2},
   },
}

---@class BossGlow from the faintest to the strongest
---@field first_radius number
---@field last_radius number
---@field first_alpha number
---@field last_alpha number
Config.BOSS_GLOW = {first_radius = 12, last_radius = 18, first_alpha = 0.2, last_alpha = 0.5}

---@type {reach_x: number, reach_y: number} how far from the Boss's centre a puff starts
Config.BOSS_SMOKE = {reach_x = 22, reach_y = 15}

---@class PuffConfig
---@field duration number
---@field rise_speed number
---@field first_radius number
---@field last_radius number
---@field alpha number at first
Config.PUFF = {duration = 0.9, rise_speed = 28, first_radius = 2, last_radius = 7, alpha = 0.4}

---@class SoundConfig
---@field max_pan number
---@field repeat_delay number seconds from one start of a sound to the next, at least
---@field repeat_delays table<string, number> the same for the sounds that a full Formation makes all the time
---@field charge_rise number semitones that `charging` climbs while a Charge builds up
---@field scales table<string, integer[]> semitones above an instrument's own pitch, by its file name

---@type SoundConfig
Config.SOUND = {
   max_pan = 0.5, repeat_delay = 0.05, charge_rise = 24,
   repeat_delays = {enemy_shot = 0.1, attack_warning = 0.15},
   scales = {combo_hit = {0, 2, 3, 5, 7, 8, 10, 12}},
}

---@class SoundGroup sounds, Songs or Jingles that get louder or softer together
---@field level number dB on top of the volumes in the files
---@field names string[] files in `instruments/` or `songs/`
---@field trims table<string, number>? dB on top of the level, for Songs and Jingles: their files have no volume

---@type table<string, SoundGroup>
Config.SOUND_GROUPS = {
   explosions = {level = 0, names = {"boss_explosion", "ship_explosion"}},
   ship_hits = {level = -1, names = {"player_hit", "shield_break"}},
   cues = {level = -1.5, names = {"heat_high", "powerup_ending"}},
   attack_cues = {level = 2.5, names = {"attack_warning", "dive"}},
   rewards = {
      level = -1, names = {"powerup", "treasure", "best_combo", "multi_kill", "powerup_drop", "achievement"},
   },
   combo_hits = {level = -7.5, names = {"combo_hit"}},
   jingles = {
      level = 4.5, names = {"boss_warning", "get_ready", "new_record", "victory", "wave_clear"},
      trims = {new_record = -1.5, victory = -1},
   },
   charged_shot = {level = 2, names = {"charged_shot"}},
   charge = {level = 0, names = {"charging", "burnout"}},
   kills = {level = -3, names = {"kill", "absorber_burst", "elite_absorber_burst"}},
   shots_and_hits = {level = -3.5, names = {"shot", "rapid_shot", "pierce_shot", "hit", "reflect", "absorb"}},
   combat_songs = {level = 1, names = {"combat_1", "combat_2", "combat_3"}},
   boss_song = {level = 0, names = {"boss"}},
   title_and_game_over = {level = 2, names = {"title", "game_over"}, trims = {title = -0.5}},
   enemy_shots = {level = 0.5, names = {"enemy_shot"}},
   small_sounds = {level = -4, names = {"menu_move", "menu_confirm", "settle", "firework"}},
   boss_message = {level = 0, names = {"static", "boss_voice"}},
}

-- What slow motion can slow separately.
local EVERYTHING = {"ship", "enemies", "shots", "effects"}
Config.TIME_GROUPS = EVERYTHING

-- Each slow motion falls to `slowest` over `ramp_down` seconds, holds, and eases
-- back over the last `ramp_up` of its `duration`. See src/slow_motion.lua.
Config.SLOW_MOTIONS = {
   charged_impact = {
      duration = 14 / 60, slowest = 0.08, ramp_down = 2 / 60, ramp_up = 8 / 60, slows = {"enemies", "shots"},
   },
   player_hit = {duration = 10 / 60, slowest = 0.2, ramp_down = 1 / 60, ramp_up = 6 / 60, slows = EVERYTHING},
   wave_clear = {duration = 12 / 60, slowest = 0.3, ramp_down = 2 / 60, ramp_up = 8 / 60, slows = {"enemies"}},
   boss_death = {duration = 30 / 60, slowest = 0.05, ramp_down = 3 / 60, ramp_up = 15 / 60, slows = EVERYTHING},
   ship_destroyed = {
      duration = Config.SHIP_DESTRUCTION.duration + 1 / 60, slowest = 0.35, ramp_down = 0, ramp_up = 0,
      slows = EVERYTHING,
   },
}

Config.POWERUPS = {
   rapid_fire = {duration = 5, shots = 3, interval = 5 / 60}, -- what one tap fires, `interval` seconds apart
   piercing = {duration = 4},
   shield = {duration = 6, size = 14, health = 1, alpha = 0.16},
   health = {health = 1},
}
---@type number seconds before the end of a powerup, when its Cue sounds and the shield starts to blink
Config.POWERUP_ENDING = 1
Config.POWERUP_TYPES = {"rapid_fire", "piercing", "shield", "health"}

-- A dropped powerup rises, then falls, and drifts towards a ship in range.
Config.POWERUP_DROP = {
   size = 6,
   score = 100,
   rise_speed = 60, rise_duration = 0.5,
   fall_speed = 30,
   lost_below = 20, -- how far under the field it is given up
   magnet_range = 48, magnet_speed = 96, magnet_pull = 480,
   delivery_duration = 0.4, -- from the last Treasure to the ship, shorter than PLAYER.exit_duration
}

-- What changes from wave to wave; src/difficulty.lua does the sums. `per_wave`
-- counts up to the end of the first cycle, `late_growth` by the square root of the
-- waves after it and `per_cycle` from 1. `min` and `max` are limits.
Config.DIFFICULTY = {
   dive_chance = {base = 0.15, per_wave = 0.025, late_growth = 0.01, max = 0.8},
   dive_rate = {base = 6, per_wave = -0.25, late_growth = -5 / 60, min = 1},
   shoot_rate = {base = 12, per_wave = -0.45, late_growth = -10 / 60, min = 3},
   dive_speed = {base = 90, per_wave = 6, late_growth = 3, max = 240},
   bullet_speed = {base = 120, per_cycle = 12, max = 240},
   -- the boss: 50 health in cycle 1 and a quarter more in each one after it, and
   -- a tenth less between its shots and minions, down to half
   boss_health = {base = 37.5, per_cycle = 12.5},
   boss_shoot_rate = {base = 22 / 60, per_cycle = -2 / 60, min = 10 / 60},
   boss_spawn_rate = {base = 49.5 / 60, per_cycle = -4.5 / 60, min = 22.5 / 60},
}

-- What every enemy shares.
Config.ENEMY = {
   warning_duration = 0.5,
   warning_blinks = 3,
   recoil = 2, recoil_duration = 0.12,
   trail = {copies = 3, delay = 4 / 60, first_alpha = 0.37, last_alpha = 0.12},
   invincible_duration = 5 / 60, -- after a hit
   idle_head_start = 0.5, -- least share of an idle already behind an enemy that takes its place
   contact_damage = 1,
   chase_speed = 48,
   return_speed = 120,
   return_margin = 4, -- divers turn back this far above the bottom edge
}

-- A behavior is a looping list of {action, duration, scale}. A duration,
-- `health`, `shoot_rate` and `spawn_rate` can name a Config.DIFFICULTY field, and
-- the optional scale multiplies the duration. `kind` selects how the enemy
-- reacts to being hit: foes take damage, reflectors shoot back, absorbers
-- swallow the bullet.
local SHOOTER = {{"idle", "shoot_rate"}, {"shoot", 1}}
local ELITE_SHOOTER = {{"idle", "shoot_rate", 0.7}, {"shoot_aimed", 1}}
local DIVER = {{"idle", "dive_rate"}, {"dive", 1}}
local ELITE_DIVER = {{"idle", "dive_rate", 0.8}, {"dive", 1}}
local BOSS = {{"shoot_loop", 3}, {"spawn_minions", 3}, {"idle", 3}}

-- Keys are the letters of the wave DSL, and the names of the sprites in
-- src/sprites.lua; capitals are elites. The treasure isn't in the DSL, so
-- it has a full name.
Config.ENEMIES = {
   p = {
      kind = "foe", health = 1, size = 6, score = 16, drop = 0.03, sway = true, behavior = SHOOTER,
      death_sound = "kill",
   },
   P = {
      kind = "foe", elite = true, health = 2, size = 8, score = 48, drop = 0.06, sway = true,
      behavior = ELITE_SHOOTER, death_sound = "kill",
   },
   k = {
      kind = "foe", health = 2, size = 8, score = 32, drop = 0.08, sway = true, behavior = DIVER,
      death_sound = "kill",
   },
   K = {
      kind = "foe", elite = true, health = 4, size = 10, score = 64, drop = 0.16, sway = true,
      behavior = ELITE_DIVER, chases = true, death_sound = "kill",
   },
   r = {
      kind = "reflector", health = 3, size = 8, score = 160, drop = 0.15, sway = true, death_sound = "kill",
   },
   R = {
      kind = "reflector", elite = true, health = 5, size = 10, score = 336, drop = 0.3, sway = true,
      death_sound = "kill",
      split = {offset = 8, speed = 90}, -- sends back two shots, moving apart
   },
   a = {
      kind = "absorber", health = 1, size = 8, score = 256, drop = 0.15, sway = true,
      max_stored = 3, spit_delay = 1.5, spit_interval = 0.25,
      death_sound = "kill", burst_sound = "absorber_burst",
   },
   A = {
      kind = "absorber", elite = true, health = 2, size = 10, score = 512, drop = 0.3, sway = true,
      max_stored = 5, spit_delay = 1, spit_interval = 0.2, shards = 8,
      death_sound = "elite_absorber_burst",
   },
   -- these two patrol, turning `patrol_margin` before the field's edges
   treasure = {
      kind = "foe", health = 1, size = 8, score = 500, drop = 1,
      home_x = FIELD.center_x, home_y = 22, speed = 75, patrol_margin = 8,
      glow = Config.BOBBING_GLOWS.treasure, death_sound = "kill",
   },
   B = {
      kind = "boss", health = "boss_health", size = 28, score = 800,
      home_x = FIELD.center_x, home_y = 64, speed = 60, patrol_margin = 32,
      behavior = BOSS, shoot_rate = "boss_shoot_rate", spawn_rate = "boss_spawn_rate",
      shows_damage = true, death_sound = "boss_explosion",
   },
}

---@class AchievementRulesConfig
---@field near_misses integer Enemy shots that just miss the ship
---@field near_miss_distance number between the centres of the ship and the shot
---@field near_miss_duration number seconds
---@field first_hard_wave integer from where clearing a Wave unhurt or without a Charged Shot counts
---@field misses integer
---@field alive_share number of the Wave's Enemies, while the shots miss
---@field missed_bursts integer
---@field cycle integer
---@field combo integer
---@field enemies_destroyed integer
Config.ACHIEVEMENT_RULES = {
   near_misses = 5, near_miss_distance = 16, near_miss_duration = 3,
   first_hard_wave = 5,
   misses = 10, alive_share = 0.8, missed_bursts = 3,
   cycle = 3, combo = 15, enemies_destroyed = 1000,
}

local RULES = Config.ACHIEVEMENT_RULES

---@type AchievementConfig[] in the order of the list
Config.ACHIEVEMENTS = {
   {id = "boss_beaten", name = "Our Base Now", rule = "Beat a boss"},
   {id = "third_cycle", name = "I Want More", rule = "Reach cycle "..RULES.cycle},
   {id = "combo", name = "On a Roll", rule = "Build a combo of "..RULES.combo},
   {
      id = "enemies_destroyed", name = "Pest Control", goal = RULES.enemies_destroyed,
      rule = "Destroy "..RULES.enemies_destroyed.." enemies",
   },
   {
      id = "near_misses", name = "Bullet Ballet",
      rule = "Let "..RULES.near_misses.." shots just miss you in "..RULES.near_miss_duration.." seconds",
   },
   {
      id = "wave_without_damage", name = "Untouchable",
      rule = "Clear a wave unhurt, from wave "..RULES.first_hard_wave.." on",
   },
   {id = "wave_with_full_charges", name = "Big Friggin' Gun", rule = "Clear a wave with full charges only"},
   {
      id = "wave_without_charged_shot", name = "Small Arms",
      rule = "Clear a wave with no full charge, from wave "..RULES.first_hard_wave.." on",
   },
   {
      id = "misses_in_a_row", name = "Warning Shots", secret = true,
      rule = "Miss "..RULES.misses.." shots in a row, most enemies alive",
   },
   {
      id = "missed_bursts_in_a_row", name = "Spray and Pray", secret = true,
      rule = "Miss with "..RULES.missed_bursts.." rapid fire bursts in a row",
   },
}

Config.ACHIEVEMENT_NOTICE_DURATION = 4

return Config
