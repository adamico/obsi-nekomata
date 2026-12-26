-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 130.81,
  volume = 0.3,
  reverb = 0.35,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.35,
      morph = 0.6,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 50, decay = 170 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 19, attack = 0, hold = 0, decay = 170 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.5,
      timbre = 0.6,
      morph = 0.6,
      pin = 1800,
      delay = 60,
      amp = 0.7,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 10, hold = 60, decay = 280 },
        { lfo = synth.LFO_RAMP_DOWN, rate = 38, dest = synth.LEVEL, amount = 0.9 },
      },
    },
  },
}
