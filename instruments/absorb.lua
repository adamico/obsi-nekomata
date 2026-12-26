-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 233.08,
  volume = 0.3,
  parts = {
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0.4,
      morph = 0.1,
      filter = synth.LOWPASS,
      cutoff = 0.55,
      resonance = 0.3,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 70, decay = 40 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -16, attack = 100, hold = synth.FOREVER, decay = 0 },
      },
    },
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0.4,
      morph = 0.1,
      transpose = -9,
      delay = 125,
      filter = synth.LOWPASS,
      cutoff = 0.6,
      resonance = 0.3,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 45, decay = 60 },
        { shape = synth.AHD, dest = synth.PITCH, amount = 9, attack = 80, hold = synth.FOREVER, decay = 0 },
      },
    },
  },
}
