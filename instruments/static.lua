-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 1800,
  volume = 0.8,
  parts = {
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.5,
      timbre = 0.55,
      morph = 0.1,
      amp = 2,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 10, hold = 420, decay = 70 },
        { lfo = synth.LFO_SQUARE, rate = 17, dest = synth.LEVEL, amount = 0.3 },
      },
    },
  },
}
