-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 65.41,
  volume = 0.33,
  parts = {
    {
      model = synth.VA_VCF,
      harmonics = 0.66,
      timbre = 0.5,
      morph = 0.25,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 3, hold = 650, decay = 340 },
        { shape = synth.AHD, dest = synth.PITCH, amount = 36, attack = 0, hold = 0, decay = 900 },
        { shape = synth.AHD, dest = synth.TIMBRE, amount = -0.12, attack = 900, hold = synth.FOREVER, decay = 0 },
        { lfo = synth.LFO_SQUARE, rate = 15, dest = synth.LEVEL, amount = 0.55 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.45,
      timbre = 0.5,
      morph = 0.3,
      pin = 500,
      amp = 0.35,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 3, hold = 100, decay = 800 },
        { shape = synth.AHD, dest = synth.PITCH, amount = 24, attack = 0, hold = 0, decay = 900 },
      },
    },
  },
}
