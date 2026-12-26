-- Song file written by the nekomata song editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  bpm = 160,
  instruments = {
    song_bass_short = require("instruments.song_bass_short"),
    song_bell = require("instruments.song_bell"),
    song_fanfare = require("instruments.song_fanfare"),
    song_kick = require("instruments.song_kick"),
  },
  phrases = {
    melody = {
      steps_per_beat = 4,
      instrument = "song_fanfare",
      steps = {
        "F3", "-", "F3", "-",
        "F#3", "&", "&", "&",
        "-",
      },
    },
    low = {
      steps_per_beat = 4,
      instrument = "song_bass_short",
      steps = {
        "F2", { note = "F2", volume = 0.6 }, "F2", { note = "F2", volume = 0.6 },
        "F#2", "F#2", "F#2", { note = "F#2", volume = 0.7 },
        "-",
      },
    },
    kick = {
      steps_per_beat = 4,
      instrument = "song_kick",
      steps = {
        "C2", "-", "C2", "-",
        "C2", "-", "-", "-",
        "-",
      },
    },
    bell = {
      steps_per_beat = 4,
      instrument = "song_bell",
      steps = {
        "-", "-", "-", "-",
        "F#5", "-", "-", "-",
        "-",
      },
    },
  },
  chains = {
    melody = { "melody" },
    low = { "low" },
    kick = { "kick" },
    bell = { "bell" },
  },
  rows = {
    { "melody", "low", "kick", "bell", stop = true },
  },
}
