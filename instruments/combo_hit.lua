-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  model = synth.FM2,
  harmonics = 0.47,
  timbre = 0.25,
  morph = 0.5,
  freq = 698.46,
  volume = 0.31,
  reverb = 0.15,
  amp = 1,
  aux = 0,
  mods = {
    { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 10, decay = 120 },
    { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.3, attack = 0, hold = 0, decay = 60 },
  },
}
