-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  model = synth.STRING_MACHINE,
  harmonics = 0.33,
  timbre = 0.38,
  morph = 0.2,
  freq = 174.61,
  volume = 0.0963,
  reverb = 0.4,
  transpose = -12,
  amp = 1.5,
  aux = 0.5,
  mods = {
    { shape = synth.ADSR, dest = synth.LEVEL, amount = 1, attack = 120, decay = 300, sustain = 0.8, release = 300 },
  },
}
