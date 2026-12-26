-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 349.23,
  volume = 0.564,
  parts = {
    {
      model = synth.VA_VCF,
      harmonics = 0.62,
      timbre = 0.45,
      morph = 0.25,
      filter = synth.LOWPASS,
      cutoff = 0.75,
      resonance = 0.1,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 3, hold = 40, decay = 90 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 24, attack = 0, hold = 15, decay = 130 },
        { shape = synth.AHD, dest = synth.TIMBRE, amount = -0.15, attack = 110, hold = synth.FOREVER, decay = 0 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.25,
      morph = 0.5,
      transpose = -19,
      amp = 0.5,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 10, decay = 80 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 12, attack = 0, hold = 0, decay = 40 },
      },
    },
  },
}
