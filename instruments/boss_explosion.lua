-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 65.41,
  volume = 0.477,
  reverb = 0.4,
  parts = {
    {
      model = synth.VA_VCF,
      harmonics = 0.65,
      timbre = 0.6,
      morph = 0.25,
      amp = 1.3,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 450, decay = 1000 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 31, attack = 0, hold = 0, decay = 800 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.35, attack = 0, hold = 0, decay = 900 },
      },
    },
    {
      model = synth.FILTERED_NOISE,
      harmonics = 0.1,
      timbre = 0.85,
      morph = 0.1,
      pin = 1700,
      filter = synth.LOWPASS,
      cutoff = 0.85,
      resonance = 0.1,
      amp = 1.8,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 500, decay = 1100 },
        { shape = synth.AHD, dest = synth.CUTOFF, amount = -0.45, attack = 1300, hold = synth.FOREVER, decay = 0 },
        { lfo = synth.LFO_RAMP_DOWN, rate = 12.5, dest = synth.LEVEL, amount = 0.6 },
      },
    },
  },
}
