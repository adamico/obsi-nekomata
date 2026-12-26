-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  model = synth.HI_HAT,
  harmonics = 0.35,
  timbre = 0.8,
  morph = 0.65,
  freq = 290,
  volume = 0.0963,
  pin = 290,
  amp = 2,
  aux = 0,
  mods = {
    { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 0, hold = 25, decay = 85 },
  },
}
