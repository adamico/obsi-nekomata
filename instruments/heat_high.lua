-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 349.23,
  volume = 0.85,
  reverb = 0.1,
  parts = {
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0,
      morph = 0.48,
      filter = synth.LOWPASS,
      cutoff = 0.85,
      resonance = 0.1,
      amp = 1.6,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 230, decay = 10 },
        { lfo = synth.LFO_RAMP_DOWN, rate = 12.5, dest = synth.LEVEL, amount = 0.9 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.65,
      morph = 0.6,
      amp = 0.6,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 230, decay = 10 },
        { lfo = synth.LFO_RAMP_DOWN, rate = 12.5, dest = synth.LEVEL, amount = 0.9 },
      },
    },
  },
}
