-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 349.23,
  volume = 0.113,
  reverb = 0.3,
  parts = {
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0,
      morph = 0.48,
      detune = -7,
      filter = synth.LOWPASS,
      cutoff = 0.72,
      resonance = 0.15,
      amp = 1,
      aux = 0,
      pan = -0.3,
      mods = {
        { shape = synth.ADSR, dest = synth.LEVEL, amount = 1, attack = 6, decay = 220, sustain = 0.75, release = 90 },
        { lfo = synth.LFO_SINE, rate = 5.2, dest = synth.PITCH, amount = 0.12 },
      },
    },
    {
      model = synth.VA,
      harmonics = 0.5,
      timbre = 0,
      morph = 0.48,
      detune = 7,
      filter = synth.LOWPASS,
      cutoff = 0.72,
      resonance = 0.15,
      amp = 1,
      aux = 0,
      pan = 0.3,
      mods = {
        { shape = synth.ADSR, dest = synth.LEVEL, amount = 1, attack = 6, decay = 220, sustain = 0.75, release = 90 },
        { lfo = synth.LFO_SINE, rate = 5.2, dest = synth.PITCH, amount = 0.12 },
      },
    },
  },
}
