-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 174.61,
  volume = 0.36,
  parts = {
    {
      model = synth.VA_VCF,
      harmonics = 0.62,
      timbre = 0.34,
      morph = 0.25,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 30, hold = 1500, decay = 60 },
        { shape = synth.AHD, dest = synth.PITCH, amount = 24, attack = 1000, hold = synth.FOREVER, decay = 0 },
        { shape = synth.AHD, dest = synth.LEVEL, amount = 0.5, attack = 1000, hold = synth.FOREVER, decay = 0 },
        { lfo = synth.LFO_TRIANGLE, rate = 16, dest = synth.LEVEL, amount = 0.3 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.1,
      morph = 0.5,
      transpose = -12,
      amp = 0.12,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 30, hold = 1500, decay = 60 },
        { shape = synth.AHD, dest = synth.PITCH, amount = 24, attack = 1000, hold = synth.FOREVER, decay = 0 },
        { shape = synth.AHD, dest = synth.TIMBRE, amount = 0.2, attack = 1000, hold = synth.FOREVER, decay = 0 },
      },
    },
  },
}
