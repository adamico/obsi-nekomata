-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 110,
  volume = 0.42,
  reverb = 0.3,
  parts = {
    {
      model = synth.VA_VCF,
      harmonics = 0.6,
      timbre = 0.7,
      morph = 0.25,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 90, decay = 420 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 24, attack = 0, hold = 0, decay = 160 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.25, attack = 0, hold = 0, decay = 260 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.7,
      timbre = 0.8,
      morph = 0.75,
      pin = 2600,
      amp = 3,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 120, decay = 480 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 12, attack = 0, hold = 0, decay = 400 },
        { lfo = synth.LFO_RAMP_DOWN, rate = 26, dest = synth.LEVEL, amount = 0.85 },
      },
    },
  },
}
