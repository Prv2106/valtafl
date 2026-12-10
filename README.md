<p align="center">
  <img src="docs/media/logo.png" alt="Valtafl logo" width="240">
</p>

<h1 align="center">Valtafl</h1>

<p align="center">
  A tactile, offline-first 3D chess game featuring Nordic-inspired totemic pieces, local pass-and-play with dynamic POV rotation, and an integrated Stockfish engine.
</p>

<p align="center">
  <img src="docs/media/demo.gif" alt="Valtafl demo: the opening logo lands in the menu, then a pass-and-play game ends in a four-move checkmate" width="720">
</p>

---

## Features

- **Offline-first 3D chess.** No accounts, no servers. Everything runs locally.
- **Nordic totemic pieces.** The board and pieces are built procedurally in code, styled after carved Norse totems.
- **Pass & Play with 180° POV flip.** In local two-player games the camera turns to face whoever moves next.
- **Toggleable move highlights.** Legal destinations, captures and the last move can be shown or hidden.
- **2-move rewind.** Take back the last full move (one ply per side).
- **Replays in PGN and JSON.** Export a game as standard PGN, or as JSON for exact in-game replay.
- **Lobby and league.** Register players, see an Elo leaderboard and the history of every game, resume unfinished games, and watch any past game again.
- **Original piano soundtrack.** A short A-minor piece written for Valtafl and synthesised in code, so there are no audio files or licences involved.
- **Stockfish opponent.** Play against a bundled Stockfish binary over UCI, with adjustable strength.

## Stack

| Layer | Technology |
|-------|------------|
| Engine | [Godot 4](https://godotengine.org/), statically typed GDScript |
| Chess AI | [Stockfish](https://stockfishchess.org/) via UCI (bundled in `bin/`) |
| Tests | [GUT](https://github.com/bitwes/Gut) (Godot Unit Test) |
| Targets | macOS (arm64), Windows (x64) |

## Layout

```
game/
  assets/       branding, models
  src/core/     headless chess rules (no Node or scene dependencies)
  src/view/     3D board, pieces, camera, input
  src/ui/       menus and HUD
  tests/        GUT unit tests
bin/            Stockfish binaries (not committed)
```

## Development

```bash
make check      # static checks / parse all scripts
make test       # run GUT tests headless
make run        # launch the game
make export-mac # build/mac/Valtafl-macos.zip: ad-hoc signed .app with Stockfish inside
make export-win # build/win/: Valtafl.exe with stockfish.exe beside it
```

Requires `godot` (4.x) on `PATH` and the Stockfish binaries in `bin/`:
`bin/macos/stockfish` and `bin/windows/stockfish.exe` (from the [official releases](https://github.com/official-stockfish/Stockfish/releases)).
Exports also need the Godot 4.7.2 export templates (Editor > Manage Export Templates).
Without them the game still runs; only "vs AI" is disabled.

See [PRD.md](PRD.md) for the roadmap and [AGENTS.md](AGENTS.md) for architecture rules.

## License

Valtafl is released under the [MIT License](LICENSE).

The desktop builds bundle [Stockfish](https://stockfishchess.org/), a separate program that Valtafl starts and talks to over UCI. Stockfish is licensed under the GNU GPL v3: its licence text ships with every build (`Stockfish-Copying.txt` on macOS, `Copying.txt` on Windows), and its source code is available from the [official repository](https://github.com/official-stockfish/Stockfish). [GUT](https://github.com/bitwes/Gut), used for tests, is MIT-licensed.
