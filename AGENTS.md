# Agent notes

Read `NEKOMATA_AGENTS.md` first: how this engine's API, live reload and project
files work. `nekomata refresh` keeps it current, so this file holds what is
particular to this game.

## Notes for this game

Mode: code

OBSI is a one-button space shooter in Lua 5.5. This repository is the game's only
home: its older versions for other engines are not maintained.

- `docs/development.md`: read it for the layout of the code, the screen, the sprite
  sheet and the saves. After changing `sprites.png`, run `python3 tools/bake_sheets.py`.
- `CODING_STANDARDS.md`: read it before writing or reviewing code. Where it differs
  from `NEKOMATA_AGENTS.md`, it wins.
- `GLOSSARY.md`: use its terms for game concepts.

### Test

```bash
./run_tests.sh        # all tests; list new files in tests.lua
nekomata check .      # starts the game without a window
./lint.sh             # Lua linter; any warning is a failure
git config core.hooksPath .githooks   # once per clone: lints each commit
```

CI runs all three checks on every pull request: the first two with the workflow Nekomata
shares between games, the linter in a job of its own.

Fix a lint warning in the code. Turn a rule off only where the linter is wrong, with
`---@diagnostic` on that line: `nekomata refresh` rewrites `.luarc.json`. The version of
the linter, lua-language-server, is in `.lua-language-server-version`, for `lint.sh` and CI.

The oldest supported engine version is in `.nekomata-version`, and nowhere else but
the README. Run `nekomata refresh` with that version, so that the manual and the API
stubs describe what the game can use.

### Workflow

1. **Grill**: stress-test the idea before writing code (`grill-me`, `grill-with-docs`).
2. **Spec**: capture the agreed scope as an issue (`to-spec`).
3. **Tickets**: split the spec into issues (`to-tickets`). Triage other incoming
   issues with `triage`.
4. **Implement**: one ticket (`implement`) or a whole spec (`implement-spec`), tests
   first.

These skills come from the `mattpocock-skills` plugin, enabled in
`.claude/settings.json`. They rely on:

- `docs/agents/issue-tracker.md`: GitHub issues, grouped under milestones.
- `docs/agents/triage-labels.md`: the five triage labels.
- `docs/agents/domain.md`: how to use `GLOSSARY.md` and the ADRs.

Keep only code and docs that agents or players use. Plan features in GitHub issues,
not in design documents.

### Releases

The game is on Nekomata's community page, which plays one fixed commit on one engine
version. To update it, set `VERSION` in `src/config.lua`, which the title screen shows,
with notes for the players in `docs/releases/<version>.md`, and merge that. Once the
checks pass on `main`, GitHub tags and publishes the release. Within about an hour an
issue in `nekomata-engine/nekomata` asks for the new version, and the maintainer accepts
it with the `accept-game` label.

The page keeps the game on the engine version it has there. When a release is tested on
another one, add the line `Nekomata version: 4.3.0`, with that version, to its notes.
