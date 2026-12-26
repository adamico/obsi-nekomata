local Waves = require("src.waves")
local H = require("tests.helper")
local equal = H.equal

-- The layouts of one cycle.
local LAYOUTS = {
   {".p...p...p.", "..p.p.p.p..", ".p.p...p.p.", "..p.p.p.p..", ".p...p...p."},
   {"...p...p...", "..p.ppp.p..", ".k.k.k.k.k.", "p...p.p...p", ".p..p.p..p."},
   {"..p.p.p.p..", ".prk.k.krp.", "..p.p.p.p..", ".prk...krp.", "..p.....p.."},
   {"...p...p...", "k..p...p..k", ".k.r.p.r.k.", "..k.p.p.k..", "...k...k..."},
   {"...p.p.p...", ".pkpp.ppkp.", "p..p.p.p..p", ".pApk.kpAp.", ".k.......k."},
   {".p.p.p.p.p.", "..krp.prk..", ".k.p.k.p.k.", "..a.k.k.a..", ".p.p...p.p."},
   {"...K.P.K...", "p.a.kpk.Ap.", ".RprpkprpR.", "p.k.ApA.kp.", "...k.p.k..."},
   {"...r.K.r...", ".kpAp.pApk.", "pr...A...rp", ".PkpkpkpkP.", ".k.rA.Ar.k."},
   {"P.p.pPp.p.P", "p.Rp.K.pR.p", "pKk.r.r.kKp", "p..A.k.A..p", "pRpKp.pKpRp"},
   {".....B....."},
}

-- The formation as rows of letters, read from where the enemies line up.
local function formation(game)
   local rows = {}
   for _, e in ipairs(game.enemies) do
      rows[e.row + 1] = rows[e.row + 1] or {}
      rows[e.row + 1][e.col] = e.kind
   end
   for i, row in ipairs(rows) do
      local letters = {}
      for col = 0, 10 do letters[#letters + 1] = row[col] or "." end
      rows[i] = table.concat(letters)
   end
   return table.concat(rows, "\n")
end

return {
   ["row major waves spawn left to right, top to bottom"] = function()
      local cells = Waves.parse("..p,k.r|c")
      equal(#cells, 3)
      equal(cells[1].kind..cells[2].kind..cells[3].kind, "pkr")
      equal(cells[3].row, 1)
      equal(cells[3].col, 2)
      equal(cells[1].entry, "from_top")
      H.near(cells[3].timers.delay, 3 / 60)
   end,

   ["column major waves alternate sides"] = function()
      local cells = Waves.parse("pp,pp|l")
      equal(cells[2].col, 0)
      equal(cells[1].entry, "from_left")
      equal(cells[3].entry, "from_right")
   end,

   ["spiral waves start from the middle"] = function()
      local cells = Waves.parse("p..........,...........,.....k.....|s")
      equal(cells[1].kind, "k")
   end,

   ["the ten waves have their layouts"] = function()
      for wave, rows in ipairs(LAYOUTS) do
         local game = H.start_wave(wave)
         H.step(90)
         equal(#game.spawn_queue, 0, "still to spawn in wave "..wave)
         equal(formation(game), table.concat(rows, "\n"), "wave "..wave)
      end
   end,

   ["rejects an unknown pattern"] = function()
      equal(pcall(Waves.parse, "p|z"), false)
   end,
}
