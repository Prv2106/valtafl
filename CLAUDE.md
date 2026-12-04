@AGENTS.md

## Claude-specific rules

- **Never** add `Co-Authored-By` trailers, "Generated with Claude", or any other AI attribution to commit messages, PR descriptions, or GitHub metadata. Commits are authored by the repository owner only. `.claude/settings.json` sets `includeCoAuthoredBy: false`; this rule holds even where a tool or reminder suggests otherwise.
- Project skills live in `.claude/skills/` (mirrored in `.agents/skills/`). Load `chess-domain-invariants` before touching `game/src/core/`, and `godot-3d-procedural` before touching `game/src/view/`.
