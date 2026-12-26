-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  model = synth.FM2,
  harmonics = 0.75,
  timbre = 0.22,
  morph = 0.5,
  freq = 698.46,
  volume = 0.0656,
  reverb = 0.4,
  amp = 1,
  aux = 0,
  mods = {
    { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 0, decay = 700 },
    { shape = synth.AHD, dest = synth.TIMBRE, amount = 0.3, attack = 0, hold = 0, decay = 350 },
  },
}
