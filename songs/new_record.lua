-- Song file written by the nekomata song editor.
-- Hand edits that aren't plain data are lost when the editor saves.
return {
  bpm = 112,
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
        { note = "C4", volume = 0.7 }, { note = "F4", volume = 0.7 }, { note = "C4", volume = 0.7 }, { note = "F4", volume = 0.75 },
        { note = "G#4", volume = 0.8 }, { note = "F4", volume = 0.75 }, { note = "G#4", volume = 0.85 }, { note = "C5", volume = 0.9 },
        "C#5", "&", "&", { note = "C5", volume = 0.8 },
        "D#5", "&", "&", { note = "D#5", volume = 0.85 },
      },
    },
    melody_2 = {
      steps_per_beat = 4,
      instrument = "song_fanfare",
      steps = {
        "F5", "&", "&", "&",
        "&", "&", "&", "&",
        "&", "&", "-", "-",
        "-", "-", "-", "-",
      },
    },
    harmony = {
      steps_per_beat = 4,
      instrument = "song_fanfare",
      steps = {
        "-", "-", "-", "-",
        "-", "-", "-", "-",
        { note = "G#4", volume = 0.6 }, "&", "&", { note = "G#4", volume = 0.5 },
        { note = "A#4", volume = 0.6 }, "&", "&", { note = "A#4", volume = 0.5 },
      },
    },
    harmon_2 = {
      steps_per_beat = 4,
      instrument = "song_fanfare",
      steps = {
        { note = "C5", volume = 0.65 }, "&", "&", "&",
        "&", "&", "&", "&",
        "&", "&", "-", "-",
        "-", "-", "-", "-",
      },
    },
    bell = {
      steps_per_beat = 4,
      instrument = "song_bell",
      steps = {
        "-", "-", "-", "-",
        "-", "-", "-", "-",
        "G#5", "-", "F5", "-",
        "A#5", "-", "G5", "-",
      },
    },
    bell_2 = {
      steps_per_beat = 4,
      instrument = "song_bell",
      steps = {
        "F6", "-", "C6", "-",
        "G#5", "-", "F5", "-",
        "C6", "-", "G#5", "-",
        "F5", "&", "&", "&",
      },
    },
    bass = {
      steps_per_beat = 4,
      instrument = "song_bass",
      steps = {
        "F2", "-", "-", { note = "F2", volume = 0.7 },
        "F2", "-", { note = "F2", volume = 0.7 }, { note = "F2", volume = 0.7 },
        "C#2", "-", "C#2", { note = "C#2", volume = 0.7 },
        "D#2", "-", "D#2", { note = "D#2", volume = 0.7 },
      },
    },
    bass_2 = {
      steps_per_beat = 4,
      instrument = "song_bass",
      steps = {
        "F2", { note = "F2", volume = 0.6 }, "F3", { note = "F2", volume = 0.6 },
        "F2", { note = "F2", volume = 0.6 }, "F3", { note = "F2", volume = 0.6 },
        "F2", "-", "-", "-",
        "-", "-", "-", "-",
      },
    },
    kick = {
      steps_per_beat = 4,
      instrument = "song_kick",
      steps = {
        "C2", "-", "-", "-",
        "C2", "-", "-", "-",
        "C2", "-", "-", "-",
        "C2", "-", { note = "C2", volume = 0.7 }, "-",
      },
    },
    kick_2 = {
      steps_per_beat = 4,
      instrument = "song_kick",
      steps = {
        "C2", "-", "-", "-",
        "C2", "-", "-", "-",
        "C2", "-", "-", "-",
        "-", "-", "-", "-",
      },
    },
    snare = {
      steps_per_beat = 4,
      instrument = "song_snare",
      steps = {
        "-", "-", "-", "-",
        "C3", "-", "-", "-",
        "-", "-", "-", "-",
        "C3", "-", { note = "C3", volume = 0.5 }, { note = "C3", volume = 0.7 },
      },
    },
    snare_2 = {
      steps_per_beat = 4,
      instrument = "song_snare",
      steps = {
        "C3", "-", "-", "-",
        "C3", "-", "-", "-",
        "C3", "-", "-", "-",
        { note = "C3", volume = 0.4 }, { note = "C3", volume = 0.5 }, { note = "C3", volume = 0.6 }, { note = "C3", volume = 0.8 },
      },
    },
  },
  chains = {
    melody = { "melody" },
    kick = { "kick" },
    snare = { "snare" },
    bass = { "bass" },
    harmony = { "harmony" },
    bell = { "bell" },
    melody_2 = { "melody_2" },
    kick_2 = { "kick_2" },
    snare_2 = { "snare_2" },
    bass_2 = { "bass_2" },
    harmon_2 = { "harmon_2" },
    bell_2 = { "bell_2" },
  },
  rows = {
    { "melody", "kick", "snare", "bass", "harmony", "bell" },
    { "melody_2", "kick_2", "snare_2", "bass_2", "harmon_2", "bell_2", stop = true },
  },
}
