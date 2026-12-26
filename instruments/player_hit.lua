-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 103.83,
  volume = 0.58,
  reverb = 0.12,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.6,
      morph = 0.68,
      filter = synth.LOWPASS,
      cutoff = 0.8,
      resonance = 0.1,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 70, decay = 60 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 19, attack = 0, hold = 0, decay = 60 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.3, attack = 0, hold = 0, decay = 90 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.55,
      morph = 0.68,
      delay = 120,
      filter = synth.LOWPASS,
      cutoff = 0.78,
      resonance = 0.1,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 80, decay = 170 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -7, attack = 200, hold = synth.FOREVER, decay = 0 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.3, attack = 0, hold = 0, decay = 150 },
      },
    },
  },
}
