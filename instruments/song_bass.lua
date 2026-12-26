-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 87.31,
  volume = 0.149,
  parts = {
    {
      model = synth.VA_VCF,
      harmonics = 0.72,
      timbre = 0.34,
      morph = 0.25,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 45, decay = 70 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.32, attack = 1, hold = 0, decay = 90 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.25,
      morph = 0.4,
      amp = 0.6,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 25, decay = 80 },
        { shape = synth.AHD, dest = synth.TIMBRE, amount = 0.45, attack = 0, hold = 0, decay = 70 },
      },
    },
  },
}
