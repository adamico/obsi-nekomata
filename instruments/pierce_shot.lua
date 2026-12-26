-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 349.23,
  volume = 0.29,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.47,
      timbre = 0.3,
      morph = 0.5,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 40, decay = 120 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 31, attack = 0, hold = 10, decay = 200 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.2, attack = 0, hold = 0, decay = 160 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.47,
      timbre = 0.2,
      morph = 0.5,
      delay = 110,
      amp = 0.5,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 20, decay = 110 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 24, attack = 0, hold = 0, decay = 130 },
      },
    },
  },
}
