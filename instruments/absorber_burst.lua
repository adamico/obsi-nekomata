-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 196,
  volume = 0.27,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.5,
      morph = 0.7,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 60, decay = 190 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = -14, attack = 0, hold = 0, decay = 90 },
        { lfo = synth.LFO_SINE, rate = 24, dest = synth.PITCH, amount = 2.5 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.75,
      timbre = 0.5,
      morph = 0.2,
      pin = 400,
      amp = 1.2,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 30, decay = 170 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 20, attack = 0, hold = 0, decay = 150 },
      },
    },
  },
}
