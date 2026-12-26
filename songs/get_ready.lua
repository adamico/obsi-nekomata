-- Song file written by the nekomata song editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  bpm = 120,
  instruments = {
    song_bass = require("instruments.song_bass"),
    song_bell = require("instruments.song_bell"),
    song_fanfare = require("instruments.song_fanfare"),
    song_kick = require("instruments.song_kick"),
    song_snare = require("instruments.song_snare"),
  },
  phrases = {
    melody = {
      steps_per_beat = 4,
      instrument = "song_fanfare",
      steps = {
        { note = "F4", volume = 0.8 }, { note = "C4", volume = 0.7 }, { note = "F4", volume = 0.8 }, { note = "G#4", volume = 0.9 },
        "-", { note = "G#4", volume = 0.9 }, { note = "F4", volume = 0.7 }, { note = "G#4", volume = 0.8 },
        "C5", "&", "&", "&",
        "-", "-",
      },
    },
    kick = {
      steps_per_beat = 4,
      instrument = "song_kick",
      steps = {
        "C2", "-", "-", "-",
        "C2", "-", "-", "-",
        "C2", "-", "-", "-",
        "-", "-",
      },
    },
    snare = {
      steps_per_beat = 4,
      instrument = "song_snare",
      steps = {
        "-", "-", "-", "-",
        { note = "C3", volume = 0.7 }, "-", "-", "-",
        "C3", "-", { note = "C3", volume = 0.4 }, { note = "C3", volume = 0.5 },
        { note = "C3", volume = 0.7 }, "-",
      },
    },
    bass = {
      steps_per_beat = 4,
      instrument = "song_bass",
      steps = {
        "F2", "C2", "F2", "G#2",
        "-", "G#2", "F2", "G#2",
        "C3", "-", { note = "C3", volume = 0.7 }, { note = "C3", volume = 0.7 },
        "C3", "-",
      },
    },
    bell = {
      steps_per_beat = 4,
      instrument = "song_bell",
      steps = {
        "F5", "-", "-", "G#5",
        "-", "-", "-", "-",
        "C6", "&", "&", "&",
        "&", "-",
      },
    },
  },
  chains = {
    melody = { "melody" },
    kick = { "kick" },
    snare = { "snare" },
    bass = { "bass" },
    bell = { "bell" },
  },
  rows = {
    { "melody", "kick", "snare", "bass", "bell", stop = true },
  },
}
