-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 174.61,
  volume = 0.3,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.62,
      timbre = 0.35,
      morph = 0.5,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 50, decay = 170 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 24, attack = 0, hold = 0, decay = 190 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.3, attack = 0, hold = 0, decay = 120 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.75,
      timbre = 0.4,
      morph = 0.5,
      transpose = 31,
      amp = 0.35,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 0, hold = 5, decay = 110 },
      },
    },
  },
}
