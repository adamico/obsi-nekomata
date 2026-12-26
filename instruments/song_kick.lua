-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  model = synth.BASS_DRUM,
  harmonics = 0.45,
  timbre = 0.6,
  morph = 0.5,
  freq = 50,
  volume = 0.193,
  pin = 50,
  amp = 1,
  aux = 1,
  mods = {
    { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 0, hold = 10, decay = 108 },
    { shape = synth.DRUM, dest = synth.PITCH, amount = 14, attack = 0, hold = 0, decay = 28 },
  },
}
