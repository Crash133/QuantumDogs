# Damage number overlap cache implementation evidence

Implemented the per-invocation screen-rectangle cache in
`Scripts/GameFeel/feedback_damage_number_handler.gd`. The dictionary is local to
`_merge_screen_overlaps()`, uses label instance IDs, retains cached empty
rectangles through membership checks, and discards consumed and changed-survivor
entries after a successful merge. `_screen_rect()` and the existing ordered
scan/restart behavior remain unchanged.

`tests/damage_number_overlap_cache_test.gd` uses configured labels and a
test-only counting subclass. Against the unchanged handler, its 32-label
non-overlap fixture failed at 528 rectangle calls. With the cache it passes at
32 calls. The same test covers two synchronous invocations in one frame,
same-target labels, overflow-refused merge retention, survivor growth that
creates a new overlap, and middle removal with shifted array indices. Existing
real-geometry coverage remains in `tests/damage_number_overlap_test.gd`.

Targeted standalone runs passed with native exit code 0:

- `damage_number_overlap_cache_test.gd`
- `damage_number_overlap_test.gd`
- `damage_numbers_test.gd`
- `damage_number_glass_test.gd`

Each run used separate temporary `APPDATA`, `LOCALAPPDATA`, `EOL_TEST_ROOT`,
and log paths. Godot printed the environment's root-certificate-store warning;
it did not affect the exit status or assertions. The cache test printed its
PASS marker and exited 0.

No timing benchmark or rendered combat inspection was run in this focused
implementation pass. The deterministic projection-work bound is demonstrated;
there is no FPS or visual-parity claim here. The separate full-suite run and
runtime review remain with the parent/testing phase.
