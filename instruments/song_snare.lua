-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  model = synth.SNARE,
  harmonics = 0.75,
  timbre = 0.5,
  morph = 0.5,
  freq = 185,
  volume = 0.232,
  reverb = 0.35,
  pin = 185,
  amp = 1,
  aux = 1,
  mods = {
    { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 0, hold = 15, decay = 100 },
  },
}
