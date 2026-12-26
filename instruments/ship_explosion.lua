-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 87.31,
  volume = 0.52,
  reverb = 0.25,
  parts = {
    {
      model = synth.VA_VCF,
      harmonics = 0.6,
      timbre = 0.6,
      morph = 0.25,
      amp = 1.3,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 160, decay = 900 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 26, attack = 0, hold = 0, decay = 420 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.3, attack = 0, hold = 0, decay = 500 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.1,
      timbre = 0.8,
      morph = 0.1,
      pin = 2200,
      filter = synth.LOWPASS,
      cutoff = 0.8,
      resonance = 0.1,
      amp = 1.6,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 110, decay = 960 },
        { shape = synth.AHD, dest = synth.CUTOFF, amount = -0.4, attack = 800, hold = synth.FOREVER, decay = 0 },
        { lfo = synth.LFO_RAMP_DOWN, rate = 17, dest = synth.LEVEL, amount = 0.45 },
      },
    },
  },
}
