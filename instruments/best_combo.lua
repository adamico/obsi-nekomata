-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 1396.91,
  volume = 0.36,
  reverb = 0.15,
  parts = {
    {
      model = synth.VA,
      harmonics = 0.505,
      timbre = 0.5,
      morph = 0.48,
      filter = synth.LOWPASS,
      cutoff = 0.85,
      resonance = 0.1,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 170, decay = 130 },
        { lfo = synth.LFO_SQUARE, rate = 22.22, dest = synth.LEVEL, amount = 0.45 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -12, attack = 0, hold = 45, decay = 0 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -12, attack = 0, hold = 90, decay = 0 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.75,
      timbre = 0.4,
      morph = 0.5,
      transpose = 12,
      delay = 135,
      amp = 0.5,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 0, decay = 220 },
      },
    },
  },
}
