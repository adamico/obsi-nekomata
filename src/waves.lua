-- The wave DSL: "row,row,row|pattern". Rows hold one letter per grid cell, a
-- key of Config.ENEMIES or "." for nothing. The pattern picks spawn order and
-- entry style.
local Config = require("src.config")

local Waves = {}

local PATTERNS = {
   c = {order = "row_major", entry = "from_top", interval = 1 / 60},
   l = {order = "col_major", entry = "alternating", interval = 2 / 60},
   s = {order = "spiral", entry = "random", interval = 2 / 60},
}

local COMBAT_SONGS = {"combat_1", "combat_2", "combat_3"}
---@type SectionName[]
local SONG_SECTIONS = {"waves_1", "waves_4", "waves_7"}
local WAVES_PER_SECTION = 3

local COLUMNS, ROWS = Config.FORMATION.columns, 5

Waves.DEFINITIONS = {
   ".p...p...p,..p.p.p.p.,.p.p...p.p,..p.p.p.p.,.p...p...p.|c",
   "...p...p...,..p.ppp.p.,.k.k.k.k.k,p...p.p...p,.p..p.p..p.|c",
   "..p.p.p.p.,.prk.k.krp,..p.p.p.p.,.prk...krp,..p.....p..|l",
   "...p...p..,k..p...p..k,.k.r.p.r.k.,..k.p.p.k..,...k...k...|c",
   "...p.p.p..,.pkpp.ppkp,p..p.p.p..p,.pApk.kpAp,.k.......k.|s",
   ".p.p.p.p.p,..krp.prk.,.k.p.k.p.k,..a.k.k.a.,.p.p...p.p.|c",
   "...K.P.K..,p.a.kpk.Ap,.RprpkprpR,p.k.ApA.kp,...k.p.k..|l",
   "...r.K.r..,.kpAp.pApk,pr...A...rp,.PkpkpkpkP,.k.rA.Ar.k|s",
   "P.p.pPp.p.P,p.Rp.K.pR.p,pKk.rEr.kKp,p..A.k.A..p,pRpKpEpKpRp|c",
   ".....B.....|c",
}

-- Column and row distance from the middle of the grid.
local function spiral_rank(cell)
   return math.abs(cell.col - COLUMNS // 2) + math.abs(cell.row - ROWS // 2)
end

local ORDERS = {
   row_major = function(cell) return cell.row * COLUMNS + cell.col end,
   col_major = function(cell) return cell.col * ROWS + cell.row end,
   spiral = function(cell) return spiral_rank(cell) * COLUMNS * ROWS + cell.row * COLUMNS + cell.col end,
}

local function parse_cells(grid)
   local cells, row = {}, 0
   for line in grid:gmatch("[^,]+") do
      for col = 0, #line - 1 do
         local kind = line:sub(col + 1, col + 1)
         -- unknown letters are skipped: wave 9 reserves E for an enemy to come
         if Config.ENEMIES[kind] then cells[#cells + 1] = {kind = kind, row = row, col = col} end
      end
      row += 1
   end
   return cells
end

-- Waves count up through the cycles: wave 11 is the first wave of cycle 2.
function Waves.cycle(wave)
   return (wave - 1) // Config.WAVES_PER_CYCLE + 1
end

function Waves.is_boss(wave)
   return wave % Config.WAVES_PER_CYCLE == 0
end

function Waves.name(wave)
   return Waves.is_boss(wave) and "boss fight!" or "wave "..wave
end

---@param wave integer
---@return string name the combat Song of this wave's cycle
function Waves.song(wave)
   return COMBAT_SONGS[(Waves.cycle(wave) - 1) % #COMBAT_SONGS + 1]
end

---@param wave integer not a boss wave
---@return SectionName section the part of the combat Song with this wave's layers
function Waves.song_section(wave)
   return SONG_SECTIONS[(wave - 1) % Config.WAVES_PER_CYCLE // WAVES_PER_SECTION + 1]
end

-- The definition of a wave, which is the same in every cycle.
function Waves.definition(wave)
   return Waves.DEFINITIONS[(wave - 1) % Config.WAVES_PER_CYCLE + 1]
end

-- Returns the list of {kind, row, col, entry, timers = {delay}} a definition describes.
function Waves.parse(definition)
   local grid, code = definition:match("^([^|]*)|(%a)$")
   local pattern = PATTERNS[code]
   if not pattern then error("bad wave definition: "..definition, 2) end
   local cells, rank = parse_cells(grid), ORDERS[pattern.order]
   table.sort(cells, function(a, b) return rank(a) < rank(b) end)
   for i, cell in ipairs(cells) do
      cell.timers = {delay = i * pattern.interval}
      cell.entry = pattern.entry
      if pattern.entry == "alternating" then cell.entry = cell.col % 2 == 0 and "from_left" or "from_right" end
   end
   return cells
end

return Waves
