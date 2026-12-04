# Valtafl: Product Requirements

## Vision

A tactile, offline-first 3D chess game with Nordic-inspired totemic pieces, local pass-and-play with dynamic POV rotation, and an integrated Stockfish engine. No accounts and no network: launch it and play.

## Non-goals (v1)

Online multiplayer, accounts or cloud saves, mobile targets, chess variants, puzzles or training modes.

## Vertical slices

Each slice ends in a working, tested, committed and pushed state.

### Slice 1: Headless chess core and unit tests
- `core/`: board representation, piece/move types, FEN load/save.
- Full legal move generation: castling, en passant, promotion, pins and checks.
- Game end: checkmate, stalemate, 50-move rule, threefold repetition, insufficient material.
- Undo/redo history (used later by the 2-move rewind).
- SAN generation/parsing; PGN export/import; JSON replay export/import.
- GUT tests, including perft depth 1–4 on the start position and Kiwipete.
- **Done when:** `make check && make test` pass headless, with zero dependency on `Node`.

### Slice 2: Procedural 3D board and pieces
- Procedural board (alternating materials, carved border, file and rank runes) and six totemic piece meshes built in code.
- Camera rig with orbit limits; picking on the `y = 0` plane.
- Input FSM: select, show legal targets, move, promotion picker.
- Toggleable move highlights (legal targets, captures, last move, check).
- **Done when:** a full legal game can be played with the mouse against yourself.

### Slice 3: Pass & Play and rewind
- Local two-player mode with an animated **180° POV flip** after each move (can be turned off).
- **2-move rewind**: undo the last full move (one ply per side), with animation.
- Game-over screen; save a replay as PGN and as JSON; load and step through a JSON replay.
- **Done when:** two people can finish a game, rewind, and save or load a replay.

### Slice 4: Stockfish integration
- Launch the bundled binary for the current OS through `OS.create_process` / `OS.execute_with_pipe`; talk UCI.
- Difficulty presets (Skill Level and/or `UCI_Elo`, plus movetime).
- `ENGINE_THINKING` FSM state; the UI stays responsive; a missing binary is handled cleanly (disable "vs AI" and show a message).
- **Done when:** a full game against Stockfish runs on macOS with no stalls or orphaned processes.

### Slice 5: Polish and multi-OS export
- Menus, settings (highlights, POV flip, difficulty, audio), sound, tactile animations.
- Export presets for macOS arm64 (`.app`) and Windows x64 (`.exe`), each bundling its Stockfish binary.
- `make export-mac` / `make export-win` produce runnable builds in `build/`.
- **Done when:** both builds launch on clean machines and a full game against the AI works offline.
