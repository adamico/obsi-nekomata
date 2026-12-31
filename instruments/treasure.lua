-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 1396.91,
  volume = 0.267,
  reverb = 0.35,
  delay_send = 0.2,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.75,
      timbre = 0.25,
      morph = 0.5,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 200, decay = 350 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -5, attack = 0, hold = 210, decay = 0 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -4, attack = 0, hold = 140, decay = 0 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -3, attack = 0, hold = 70, decay = 0 },
      },
    },
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0.5,
      morph = 0.9,
      delay = 210,
      filter = synth.LOWPASS,
      cutoff = 0.75,
      resonance = 0.1,
      amp = 0.5,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 2, hold = 60, decay = 250 },
        { lfo = synth.LFO_SINE, rate = 9, dest = synth.PITCH, amount = 0.3 },
      },
    },
  },
}
