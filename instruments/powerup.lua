-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 783.99,
  volume = 0.241,
  reverb = 0.2,
  parts = {
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0.5,
      morph = 1,
      filter = synth.LOWPASS,
      cutoff = 0.7,
      resonance = 0.1,
      amp = 1.8,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 215, decay = 10 },
        { lfo = synth.LFO_RAMP_DOWN, rate = 13.333, dest = synth.LEVEL, amount = 0.8 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -5, attack = 0, hold = 75, decay = 0 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -2, attack = 0, hold = 150, decay = 0 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.47,
      timbre = 0.3,
      morph = 0.5,
      transpose = 10,
      delay = 225,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 160, decay = 340 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -5, attack = 0, hold = 75, decay = 0 },
        { shape = synth.AHD, dest = synth.TIMBRE, amount = 0.25, attack = 0, hold = 75, decay = 250 },
      },
    },
  },
}
