-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  model = synth.VA,
  harmonics = 0.5,
  timbre = 0.45,
  morph = 0.9,
  freq = 349.23,
  volume = 0.12,
  pan = 0,
  reverb = 0.25,
  delay_send = 0.3,
  filter = synth.LOWPASS,
  cutoff = 0.55,
  resonance = 0.25,
  amp = 1,
  aux = 0,
  mods = {
    { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 20, decay = 115 },
    { shape = synth.DRUM, dest = synth.CUTOFF, amount = 0.25, attack = 0, hold = 0, decay = 70 },
  },
}
