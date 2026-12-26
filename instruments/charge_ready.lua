-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 698.46,
  volume = 0.5,
  reverb = 0.15,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.47,
      timbre = 0.3,
      morph = 0.5,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 60, decay = 200 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.3, attack = 0, hold = 0, decay = 120 },
      },
    },
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0.45,
      morph = 0.9,
      transpose = 12,
      delay = 60,
      filter = synth.LOWPASS,
      cutoff = 0.85,
      resonance = 0.1,
      amp = 0.6,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 50, decay = 200 },
      },
    },
  },
}
