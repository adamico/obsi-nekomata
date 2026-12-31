-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 1046.5,
  volume = 0.404,
  reverb = 0.2,
  parts = {
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0.45,
      morph = 0.9,
      filter = synth.LOWPASS,
      cutoff = 0.75,
      resonance = 0.15,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 110, decay = 160 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -5, attack = 0, hold = 45, decay = 0 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -7, attack = 0, hold = 90, decay = 0 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.47,
      timbre = 0.35,
      morph = 0.5,
      delay = 90,
      amp = 0.8,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 20, decay = 200 },
      },
    },
  },
}
