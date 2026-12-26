-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 87.31,
  volume = 0.36,
  reverb = 0.1,
  parts = {
    {
      model = synth.VA_VCF,
      harmonics = 0.7,
      timbre = 0.45,
      morph = 0.25,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 130, decay = 330 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 36, attack = 0, hold = 20, decay = 260 },
        { shape = synth.AHD, dest = synth.TIMBRE, amount = -0.15, attack = 350, hold = synth.FOREVER, decay = 0 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.25,
      timbre = 0.7,
      morph = 0.25,
      pin = 260,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.DRUM, dest = synth.LEVEL, amount = 1, attack = 1, hold = 20, decay = 260 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 24, attack = 0, hold = 0, decay = 220 },
      },
    },
  },
}
