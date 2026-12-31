-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 1046.5,
  volume = 0.155,
  parts = {
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0.5,
      morph = 1,
      filter = synth.LOWPASS,
      cutoff = 0.7,
      resonance = 0.1,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 4, hold = 75, decay = 50 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -12, attack = 0, hold = 0, decay = 100 },
      },
    },
  },
}
