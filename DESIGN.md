# Valtafl design direction

**Idea: a game board in a lamp-lit hall.** The UI is a quiet frame around the board: warm dark wood, bone-coloured text, one brass accent. It carries no "Nordic" decoration (runes, knotwork, fake stone) beyond what the board and pieces already have. The board is the hero; the interface stays out of its way.

Built with one Godot `Theme` (`game/src/ui/valtafl_theme.gd`) that `main.gd` assigns to every UI layer; transitions live in `game/src/ui/ui_motion.gd`. No per-widget colour or font overrides outside that file.

## Typography

| Role | Size (px at theme scale 1.0) | Weight | Use |
|------|------------------------------|--------|-----|
| Display | 40 | Semibold | "Valtafl" wordmark in the lobby only |
| Title | 28 | Semibold | Turn status, panel titles, game result |
| Body | 18 | Regular | Labels, list rows, buttons |
| Caption | 15 | Regular | Notes, shortcut hints, secondary info |

- Font: Godot's bundled default sans (system-like, already shipped). A single display face for the wordmark is optional and needs approval (it would be an asset, OFL licence).
- Numbers in tables use tabular alignment (right-aligned columns).
- Sentence case everywhere. No all-caps labels, no letter-spacing tricks.
- Global theme scale stays `1.4` (`project.godot`), so the sizes above render larger.

## Palette (dark only)

Valtafl is a 3D scene lit like a dim room; a light UI over it would fight the board. The game stays dark on every OS and says so; it does not follow the system light/dark setting.

| Token | Hex | Role |
|-------|-----|------|
| `bg` | `#14110F` | Lobby background, 3D clear colour |
| `surface` | `#1E1A17` | Panels, lists, tab content |
| `surface_raised` | `#2A2420` | Buttons, inputs, hovered rows |
| `line` | `#3A322C` | Separators, panel borders (1 px) |
| `text` | `#EDE4D6` | Primary text (bone) |
| `text_muted` | `#A89C8C` | Secondary text, captions (≥ 4.5:1 on `surface`) |
| `text_disabled` | `#6E6459` | Disabled controls (paired with a visible shape change) |
| `accent` | `#D4A55A` | Brass: primary button, focus ring, selection, wordmark |
| `accent_text` | `#1B1510` | Text on accent fills |
| `danger` | `#D9644A` | Check, destructive actions (Discard) |
| `scrim` | `#000000` at 60 % | Behind modals |

Board materials keep their current wood/bone values; only the background and the highlight colours are aligned to these tokens.

## Spacing

4 px base. Allowed steps: 4, 8, 12, 16, 24, 32, 48. Panel padding 24, gap between controls 8–12, gap between groups 24, screen margin 32 (lobby content max width 960, centred).

## Radii and elevation

- Radius: 6 for buttons and inputs, 10 for panels. Nothing fully rounded.
- Elevation is shown by surface colour step plus a 1 px `line` border. One soft shadow (8 px, 40 % black) only on modal panels. No glows.

## Lobby

The menu sits over the live board: a glass rail on the left (New game, Games, Players, Leaderboard, then Music, Settings, Quit) and one glass page beside it; the camera shifts so the board fills the free space on the right. Lists put their actions on every row (Resume, Watch replay, Discard with a second confirming press) instead of select-then-press.

## Iconography

None for now. Text buttons only; the board itself is the visual. If icons are added later: one stroked set, 1.5 px, used only where they replace words (undo/redo arrows), never decorative.

## Motion

- Purpose only: feedback, a state change, or continuity between lobby and board.
- Tweens with `TRANS_SPRING` / `TRANS_QUART`, `EASE_OUT`; 120–220 ms for controls and modals, up to 450 ms for the lobby ↔ board transition.
- Modals: scrim fades, panel scales 0.96 → 1 and fades in; exit is faster than enter.
- Buttons: colour change on hover and press (theme styleboxes), nothing that loops.
- Every tween is interruptible (kill the previous one before starting).
- The macOS "Reduce motion" accessibility setting (read once at start, `UiMotion.reduced()`) turns transitions into instant changes and snaps the camera flip. Windows exposes no equivalent to Godot.
- Signature moments: at launch the logo flickers on like a lamp and glides into its place in the menu rail while the camera settles; when the lobby closes, the camera settles onto the board.

## Do / don't

**Do**
- One primary action per screen, in `accent`; everything else is `surface_raised`.
- Show keyboard shortcuts as quiet captions or in a help overlay, not inside button labels.
- Keep keyboard focus visible (2 px `accent` ring) and reachable with Tab in all menus.
- Write status as a plain sentence: "White to move", "Checkmate. Black wins."

**Don't**
- Gradients, glows, gradient text, emoji, "New" badges, pulsing or looping effects.
- Translucent panels over the board without blur. The lobby's glass panels (`GlassPanel` + `ValtaflTheme.glass_material()`) blur and tint what is behind them, and turn opaque with macOS Reduce transparency.
- Text over the board without a backing surface.
- Hard-coded `Color(...)` in UI files.

## Platform notes

| | macOS | Windows |
|---|-------|---------|
| Window | Native title bar, Cmd+Q / Cmd+W quit, Cmd+, opens Settings | Native title bar, Alt+F4, Esc opens the menu |
| Shortcut captions | Show ⌘ where relevant | Show Ctrl |
| File dialogs | Native (already `use_native_dialog`) | Native |
| Min. target | 44 px hit area for every button | Same |
