-- Instrument file written by the nekomata instrument editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  freq = 65,
  volume = 0.8,
  parts = {
    {
      model = synth.SPEECH,
      words = { require("words.all_your_base") },
      harmonics = 0.5,
      timbre = 0.5,
      morph = 0,
      amp = 1,
      aux = 0,
      mods = {
        { shape = synth.AHD, dest = synth.LEVEL, amount = 1, attack = 1, hold = 3100, decay = 60 },
      },
    },
  },
}
