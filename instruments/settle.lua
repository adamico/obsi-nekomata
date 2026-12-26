-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 174.61,
  volume = 0.3,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.3,
      morph = 0.5,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 8, decay = 45 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 12, attack = 0, hold = 0, decay = 20 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.3,
      timbre = 0.5,
      morph = 0.3,
      pin = 1500,
      amp = 0.5,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 0, hold = 2, decay = 15 },
      },
    },
  },
}
