-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 1046.5,
  volume = 0.21,
  reverb = 0.25,
  parts = {
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0.5,
      morph = 0.8,
      filter = synth.LOWPASS,
      cutoff = 0.75,
      resonance = 0.1,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 260, decay = 320 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -7, attack = 0, hold = 80, decay = 0 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -5, attack = 0, hold = 160, decay = 0 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.47,
      timbre = 0.3,
      morph = 0.5,
      transpose = 12,
      delay = 240,
      amp = 0.7,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 40, decay = 500 },
      },
    },
  },
}
