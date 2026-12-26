-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 1396.91,
  volume = 0.17,
  reverb = 0.3,
  parts = {
    {
      model = synth.FM2,
      harmonics = 0.47,
      timbre = 0.12,
      morph = 0.5,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 245, decay = 20 },
        { lfo = synth.LFO_RAMP_DOWN, rate = 11.11, dest = synth.LEVEL, amount = 0.7 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -7, attack = 0, hold = 90, decay = 0 },
        { shape = synth.AHD, dest = synth.PITCH, amount = -5, attack = 0, hold = 180, decay = 0 },
      },
    },
    {
      model = synth.FM2,
      harmonics = 0.47,
      timbre = 0.15,
      morph = 0.5,
      transpose = 7,
      delay = 270,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 0, decay = 420 },
      },
    },
  },
}
