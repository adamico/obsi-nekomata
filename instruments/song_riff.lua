-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 349.23,
  volume = 0.12,
  reverb = 0.2,
  parts = {
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0,
      morph = 0.48,
      detune = -8,
      filter = synth.LOWPASS,
      cutoff = 0.62,
      resonance = 0.3,
      amp = 1,
      aux = 0,
      pan = -0.2,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 70, decay = 90 },
        { shape = synth.DRUM, dest = synth.CUTOFF, amount = 0.25, attack = 0, hold = 0, decay = 110 },
      },
    },
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0,
      morph = 0.48,
      detune = 8,
      filter = synth.LOWPASS,
      cutoff = 0.62,
      resonance = 0.3,
      amp = 1,
      aux = 0,
      pan = 0.2,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 70, decay = 90 },
        { shape = synth.DRUM, dest = synth.CUTOFF, amount = 0.25, attack = 0, hold = 0, decay = 110 },
      },
    },
  },
}
