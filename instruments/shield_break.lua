-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 311.13,
  volume = 0.34,
  reverb = 0.15,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.68,
      timbre = 0.6,
      morph = 0.6,
      amp = 1.4,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 0, hold = 60, decay = 280 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 19, attack = 0, hold = 0, decay = 260 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.3, attack = 0, hold = 0, decay = 150 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.4,
      timbre = 0.7,
      morph = 0.4,
      pin = 2500,
      amp = 0.9,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 0, hold = 15, decay = 220 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -14, attack = 240, hold = 0, decay = 240 },
      },
    },
  },
}
