-- Song file written by the nekomata song editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  bpm = 120,
  instruments = {
    song_bell = require("instruments.song_bell"),
    song_fanfare = require("instruments.song_fanfare"),
  },
  phrases = {
    melody = {
      steps_per_beat = 4,
      instrument = "song_fanfare",
      steps = {
        { note = "C4", volume = 0.8 }, { note = "F4", volume = 0.8 }, { note = "G#4", volume = 0.9 }, { note = "F4", volume = 0.7 },
        { note = "G#4", volume = 0.8 }, { note = "C5", volume = 0.9 }, { note = "G#4", volume = 0.7 }, { note = "C5", volume = 0.9 },
        "F5", "&", "&", "&",
        "-", "-",
      },
    },
    harmony = {
      steps_per_beat = 4,
      instrument = "song_fanfare",
      steps = {
        "-", "-", "-", "-",
        "-", "-", "-", "-",
        { note = "C5", volume = 0.6 }, "&", "&", "&",
        "-", "-",
      },
    },
    bell = {
      steps_per_beat = 4,
      instrument = "song_bell",
      steps = {
        "-", "F5", "G#5", "F5",
        "G#5", "C6", "G#5", "C6",
        "F6", "&", "&", "&",
        "&", "-",
      },
    },
  },
  chains = {
    melody = { "melody" },
    harmony = { "harmony" },
    bell = { "bell" },
  },
  rows = {
    { "melody", "harmony", "bell", stop = true },
  },
}
