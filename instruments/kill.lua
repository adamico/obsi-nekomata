-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 349.23,
  volume = 0.33,
  reverb = 0.1,
  parts = {
    {
      model = synth.VA,
      harmonics = 0.51,
      timbre = 0.3,
      morph = 0.48,
      filter = synth.LOWPASS,
      cutoff = 0.7,
      resonance = 0.25,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 110, decay = 90 },
        { shape = synth.AHD, dest = synth.PITCH, amount = 30, attack = 180, hold = synth.FOREVER, decay = 0 },
        { shape = synth.AHD, dest = synth.CUTOFF, amount = 0.12, attack = 180, hold = synth.FOREVER, decay = 0 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.2,
      timbre = 0.5,
      morph = 0.2,
      pin = 500,
      filter = synth.LOWPASS,
      cutoff = 0.7,
      resonance = 0,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.DRUM, dest = synth.LEVEL, amount = 1, attack = 1, hold = 0, decay = 170 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 18, attack = 0, hold = 0, decay = 60 },
      },
    },
  },
}
