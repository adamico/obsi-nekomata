-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 698.46,
  volume = 0.46,
  reverb = 0.2,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.47,
      timbre = 0.25,
      morph = 0.5,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 230, decay = 220 },
        { lfo = synth.LFO_RAMP_DOWN, rate = 10, dest = synth.LEVEL, amount = 0.7 },
        { shape = synth.AHD, dest = synth.PITCH, amount = 4, attack = 0, hold = 100, decay = 0 },
        { shape = synth.AHD, dest = synth.PITCH, amount = 3, attack = 0, hold = 200, decay = 0 },
      },
    },
  },
}
