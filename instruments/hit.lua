-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 110,
  volume = 0.34,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.45,
      morph = 0.62,
      filter = synth.LOWPASS,
      cutoff = 0.7,
      resonance = 0.1,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 40, decay = 190 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 9, attack = 0, hold = 0, decay = 120 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.4, attack = 0, hold = 0, decay = 110 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.3,
      timbre = 0.6,
      morph = 0.3,
      pin = 1200,
      amp = 2.2,
      aux = 0,
      mods = {
        { shape = synth.DRUM, dest = synth.LEVEL, amount = 1, attack = 1, hold = 0, decay = 70 },
      },
    },
  },
}
