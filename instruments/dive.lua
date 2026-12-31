-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 174.61,
  volume = 0.098,
  parts = {
    {
      model = synth.VA_VCF,
      harmonics = 0.6,
      timbre = 0.45,
      morph = 0.25,
      filter = synth.LOWPASS,
      cutoff = 0.75,
      resonance = 0.1,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 10, hold = 130, decay = 190 },
        { shape = synth.AHD, dest = synth.PITCH, amount = 24, attack = 0, hold = 0, decay = 340 },
        { lfo = synth.LFO_TRIANGLE, rate = 18, dest = synth.PITCH, amount = 0.6 },
      },
    },
  },
}
