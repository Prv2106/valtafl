---
name: godot-3d-procedural
description: Conventions for Valtafl's code-first procedural 3D view layer in Godot 4 (game/src/view). Use before building board or piece meshes, materials, lighting, camera rig, POV flip, input picking, the input FSM, highlights or move animations.
---

# Godot 4 procedural 3D (view layer)

## Principles

- Everything visible is built in code. Scenes hold only a root node with a script.
- The view reads `core` state and emits move *requests*; it never decides legality.
- Static typing everywhere (`var mesh: ArrayMesh = ArrayMesh.new()`).

## Coordinate system

- The board lies on the `y = 0` plane, centred on the origin. `SQUARE_SIZE: float` is a single constant.
- Square `sq` → world: `Vector3((file - 3.5) * SQUARE_SIZE, 0, (3.5 - rank) * SQUARE_SIZE)`. White sits at +Z.
- Keep one pure helper for each direction (`square_to_world`, `world_to_square`) and unit-test them.

## Meshes

- Board: one `MeshInstance3D` for each square color, or a single `ArrayMesh` with two surfaces. Build the border, and the rune labels on files and ranks, with `SurfaceTool`.
- Totemic pieces: build profiles with `SurfaceTool` (lathe a 2D silhouette `PackedVector2Array` around Y), then add carved details (rings, crowns, horns) as extra primitives. One builder function per piece type returns an `ArrayMesh`; cache the meshes and share them across instances.
- Call `generate_normals()` and `generate_tangents()` when materials use normal maps.
- Materials: `StandardMaterial3D` with tuned `albedo_color`, `roughness` and `metallic` values, one shared instance per side. The highlight material is separate, and emissive.

## Picking (no physics)

```gdscript
func pick_square(cam: Camera3D, mouse: Vector2) -> int:
	var origin: Vector3 = cam.project_ray_origin(mouse)
	var dir: Vector3 = cam.project_ray_normal(mouse)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, dir)
	if hit == null:
		return -1
	return world_to_square(hit as Vector3)  # -1 when outside the 8×8 area
```

## Input FSM

- `enum State { IDLE, PIECE_SELECTED, PROMOTION_PICK, ANIMATING, ENGINE_THINKING, CAMERA_FLIPPING, GAME_OVER }`.
- A single `_transition(to: State)` function. Input handlers check `state` first and return early when the current state does not accept that input.

## Camera and POV flip

- The camera rig is a pivot `Node3D` at the origin with a `Camera3D` child. A flip tweens the pivot's `rotation.y` by `PI` (about 0.6 s, ease in-out) while in `CAMERA_FLIPPING`.
- Orbit is clamped (pitch roughly 25°–75°, distance limits); a flip keeps the current pitch.

## Animation and highlights

- Move pieces with `create_tween()`: lift, slide, set down. Captured pieces sink or fade. Stay in `ANIMATING` until the tween's `finished` signal fires.
- Highlights are thin quads at `y = 0.001` (legal target, capture ring, last move, check), pooled and toggled through `visible`, and gated by the user setting.
