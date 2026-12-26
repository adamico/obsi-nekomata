-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 440,
  volume = 0.5,
  parts = {
    {
      model = synth.VA_VCF,
      harmonics = 0.62,
      timbre = 0.42,
      morph = 0.25,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 20, decay = 65 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 19, attack = 0, hold = 5, decay = 75 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.25,
      morph = 0.5,
      transpose = -19,
      amp = 0.5,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 5, decay = 50 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 12, attack = 0, hold = 0, decay = 30 },
      },
    },
  },
}
