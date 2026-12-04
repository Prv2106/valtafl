---
name: chess-domain-invariants
description: Rules and invariants for Valtafl's headless chess core (game/src/core). Use before writing or changing move generation, legality, game-end detection, FEN, SAN/PGN, JSON replays, undo history or UCI parsing, and when writing core unit tests.
---

# Chess domain invariants

## Scope

`game/src/core/` only. Code there extends `RefCounted` (or is a plain `class_name` script) and never touches `Node`, `SceneTree`, rendering, or `view/` / `ui/`.

## Representation

- Squares are `int` indices `0..63`: `a1 = 0`, `h1 = 7`, `a8 = 56`, `h8 = 63`. `file = sq % 8`, `rank = sq / 8`.
- Pieces are a typed enum plus a color. Empty squares are an explicit `EMPTY` value, never `null`.
- `Move` holds `from`, `to`, `promotion` and flags (capture, en passant, castle, double push). It is a value: compare by fields.
- Position state: board, side to move, castling rights (KQkq), en passant target, halfmove clock, fullmove number. A position must round-trip through FEN exactly.

## Legality invariants

1. A legal move never leaves the mover's own king in check (pins and discovered checks included).
2. Castling requires: the right still held; the king and rook on their original squares; the squares between them empty; the king not in check, not passing through an attacked square, and not landing on one.
3. En passant is available only on the ply right after a double pawn push, and only if it is legal (watch for the horizontal pin along the rank).
4. Promotion on the last rank is mandatory: generate the Q/R/B/N variants as separate moves.
5. Castling rights are lost when the king moves, or when a rook moves from, or is captured on, its original square.
6. The halfmove clock resets on any pawn move or capture. The fullmove number increments after Black moves.

## Game-end rules

- **Checkmate**: in check and no legal moves. **Stalemate**: not in check and no legal moves.
- **50-move rule**: halfmove clock ≥ 100. Valtafl applies it, and threefold repetition, automatically: in pass-and-play nobody is there to claim the draw.
- **Threefold repetition**: the same placement, side to move, castling rights and *legal* en passant possibility, three times. Key positions by a hash or FEN with the clocks stripped.
- **Insufficient material**: K vs K, K+B vs K, K+N vs K, and K+B vs K+B with both bishops on the same square color.

## Undo and history

- `make_move` pushes an undo record (captured piece, previous castling rights, en passant target, halfmove clock, and repetition key). `unmake_move` restores the position byte-for-byte.
- Rewind in the UI = two `unmake_move` calls. The core never knows about "turns" beyond plies.

## Notation

- SAN: disambiguate by file, then rank, then both, considering legal moves only. Add `+`/`#` suffixes, write castling as `O-O`/`O-O-O`, and promotions as `e8=Q`.
- PGN export: the Seven Tag Roster, movetext, and a result token (`1-0`, `0-1`, `1/2-1/2`, `*`).
- JSON replay: `{ "version": 1, "start_fen": ..., "moves": ["e2e4", ...], "result": ... }` with moves in UCI long-algebraic form.

## Required tests (GUT, `game/tests/`)

- Perft from the start position: d1 = 20, d2 = 400, d3 = 8902, d4 = 197281.
- Kiwipete `r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1`: d1 = 48, d2 = 2039, d3 = 97862.
- Position 3 `8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1`: d1 = 14, d2 = 191, d3 = 2812, d4 = 43238.
- FEN, SAN and PGN round-trips; `make` then `unmake` restores the original FEN; each game-end rule above.
