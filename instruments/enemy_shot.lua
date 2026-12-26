-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 233.08,
  volume = 0.085,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.23,
      timbre = 0.4,
      morph = 0.6,
      filter = synth.LOWPASS,
      cutoff = 0.7,
      resonance = 0.1,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 25, decay = 70 },
        { shape = synth.DRUM, dest = synth.PITCH, amount = 14, attack = 0, hold = 0, decay = 80 },
        { shape = synth.DRUM, dest = synth.TIMBRE, amount = 0.25, attack = 0, hold = 0, decay = 60 },
      },
    },
  },
}
