# AGENTS.md: Valtafl architecture rules

These rules apply to every agent working in this repository (Claude, Codex, Cursor, and others).

## 1. Code-first procedural 3D

- Board, squares, pieces, materials and lights are built **in GDScript at runtime** (`MeshInstance3D`, `ArrayMesh`, `SurfaceTool`, `CSG*` only for prototyping, `StandardMaterial3D`).
- `.tscn` files stay minimal: a root node with a script attached. Do not hand-place geometry in the editor.
- Imported models (`game/assets/models/`) are allowed only when a piece cannot reasonably be built procedurally. They must be loaded by code, never wired up in scenes.

## 2. Strict `core/` ↔ `view/` decoupling

| Folder | May depend on | Must not depend on |
|--------|---------------|--------------------|
| `game/src/core/` | GDScript built-ins, `RefCounted`, other `core/` files | `Node`, `SceneTree`, `view/`, `ui/`, any rendering API |
| `game/src/view/` | `core/`, Godot 3D nodes | `ui/` internals |
| `game/src/ui/` | `core/` (read-only), signals from `view/` | mutating `core/` state directly |

- `core/` is pure chess: board state, move generation, legality, check/mate/draw, FEN, SAN/PGN, undo history, UCI parsing. It runs headless and is fully unit-tested.
- `view/` renders a `core` state and turns input into **move requests**. It never decides legality itself.
- Communication goes through signals and plain data (`Move`, `Square` index `0..63`, FEN strings).

## 3. Explicit input FSM

Board interaction is a finite-state machine with named states, for example:

`IDLE → PIECE_SELECTED → (MOVE_COMMITTED | IDLE)`, plus `PROMOTION_PICK`, `ANIMATING`, `ENGINE_THINKING`, `CAMERA_FLIPPING`, `GAME_OVER`.

- States are an `enum`. Transitions live in one `match` block and nowhere else.
- Input is ignored in states that do not accept it (for example, clicks while `ANIMATING` or `ENGINE_THINKING`).
- Each transition is logged in debug builds.

## 4. Picking via the `y = 0` mathematical plane

- Do **not** use physics bodies or colliders to pick squares.
- Project the mouse ray (`camera.project_ray_origin` / `project_ray_normal`) onto the plane `Plane(Vector3.UP, 0.0)` with `intersects_ray`, then convert the hit point to file/rank via the board's square size and origin.
- A ray that misses the plane, or a hit point outside the 8×8 area, is "no square".

## 5. Static GDScript typing

- Every variable, parameter, return value and constant has an explicit type (`var x: int = 0`, `func f(a: Move) -> bool:`). Use typed arrays (`Array[Move]`) and typed dictionaries where Godot supports them.
- Project settings treat untyped declarations and unsafe calls as warnings (`debug/gdscript/warnings/untyped_declaration = 1`, `unsafe_* = 1`). `make check` must pass with zero errors.

## 6. Testing

- GUT tests live in `game/tests/`, named `test_*.gd`.
- `core/` is required to have tests: perft counts from the standard positions, special moves (castling, en passant, promotion), check/mate/stalemate, the 50-move rule, threefold repetition, insufficient material, FEN round-trips and SAN/PGN round-trips.
- `make test` must be green before any commit that touches `core/`.

## 7. Git workflow

- **Conventional Commits** only: `feat:`, `fix:`, `refactor:`, `test:`, `docs:`, `chore:`, `build:`, `perf:`.
- Commits are authored by the repository owner's Git identity only. Do not change `user.name` or `user.email`.
- **No AI attribution of any kind**: no `Co-Authored-By` trailers, no "Generated with …" lines, no AI mentions in commit messages, PR bodies, tags or repository metadata.
- Work in **vertical slices** (see `PRD.md`). After each slice is verified (`make check && make test`, plus a manual run if it has UI), commit and **push to `origin/main`**.
- Never commit `bin/*` binaries, `.godot/`, `build/`, or `.claude/settings.local.json`.
