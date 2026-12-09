# Damage-number overlap cache implementation plan

> **For agentic workers:** User approved implementation by a Luna agent on 2026-12-09 after independent review. The parent reviews the resulting changes; the implementer does not delegate.

**Goal:** Reduce repeated camera projection work without changing damage-number merge behavior.

**Architecture:** Cache screen rectangles for one invocation of `_merge_screen_overlaps()`. Preserve the current ordered pair scan and restart after each successful merge. Invalidate only the surviving label's rectangle after merging; discard all cached rectangles when the invocation ends.

**Tech stack:** Existing Godot 4.7 GDScript, Label3D, Camera3D; no dependencies.

**Spec:** The user's request to plan audit item #7 carefully; the behavior requirements below are the proposed design for review.

## Approaches

1. **Per-invocation rectangle cache (recommended).** Small change to the current algorithm; removes repeated projection while preserving pair order. Comparisons are quadratic per uninterrupted scan; merge restarts retain the existing cubic worst case for a whole invocation. The default cap is 32 labels, configurable through 64.
2. **Screen-space grid.** Reduces comparisons as well, but introduces ordering, cell sizing and large-label boundary concerns. Defer until profiling establishes that comparisons are still material.
3. **Cross-frame cache or throttled scans.** Requires camera, viewport, label motion, font/text and scale invalidation, or delays merges. Avoid for this change.

## Global constraints

- Preserve oldest-surviving label selection, accumulated damage, anchor/motion, youngest remaining lifetime, color and scale behavior.
- Preserve perspective and orthographic projection, behind-camera rejection, hidden/queued label exclusion and same-frame spawn behavior.
- No persistent cache, frame-ID shortcut, scan throttling, new spatial index or change to live-number limits.
- Keep `_screen_rect(number: Label3D, camera: Camera3D) -> Rect2` geometry unchanged.
- Do not edit scenes, shaders, unrelated presentation, or native combat code.

## Review focus

- A successful merge changes text/scale and may create a new overlap; recompute the survivor before the restarted scan.
- A refused merge must leave both cached rectangles usable.
- Two invocations in the same rendered frame must not share stale rectangles.
- Camera movement, viewport changes and independent label animation between invocations must use fresh geometry.
- Removed labels must never be fetched from the cache as active candidates.

## Task 1: Lock behavior and projection-work expectations

**Files:** Extend `tests/damage_number_overlap_test.gd`; add `tests/damage_number_overlap_cache_test.gd` if separate work-count coverage is clearer. Test helpers stay in tests.

- [ ] Add a deterministic non-overlapping fixture of 32 real configured labels. Freeze handler/label processing; assert 32 live labels, nonempty rectangles and pairwise-disjoint rectangles. Count `_screen_rect` calls using a test-only handler subclass delegating to the real method, resetting the counter after setup/spawning. Baseline expectation fails because one explicit invocation performs 528 calls; target is at most 32 per invocation.
- [ ] Add a three-label chain where merging A+B enlarges A enough to overlap C. Assert one survivor, exact total, oldest anchor and youngest lifetime. This protects survivor invalidation.
- [ ] Add A separate, B/C overlapping, D separate: A's scan caches all four before B consumes C. Assert A/D remain untouched, B retains identity with B+C's total, and three labels remain after D shifts array position. This rejects caches keyed by mutable indices.
- [ ] Disable automatic handler/label processing and call twice synchronously, without `await`, changing camera/label geometry between calls. Assert the resulting merge is observed on the second invocation. Include multiple live labels for the same target to reject target-keyed caches.
- [ ] Cover perspective/orthographic cameras, behind-camera and hidden/queued labels, refused merges, and merging near the live-number cap. Reuse existing cases where they already cover the requirement.
- [ ] Run the new tests against the unchanged handler: verify that the work-count test fails for repeated projection, while behavior tests establish the baseline.

## Task 2: Add the local cache

**File:** `Scripts/GameFeel/feedback_damage_number_handler.gd`, `_merge_screen_overlaps() -> void`.

- [ ] Build the same live candidate list as today and use a local cache keyed by the label's `get_instance_id()`, never array index or target identity. Cache empty rectangles too; use membership to distinguish an empty cached rectangle from a missing entry.
- [ ] Compute a rectangle only on first use in this invocation. Preserve loop order and current restart behavior.
- [ ] On successful merge, remove the consumed candidate/cache entry and invalidate the survivor's cached rectangle before restarting. On refused merge, retain both entries.
- [ ] Keep both current call sites: each spawn and each frame. Do not introduce a cross-invocation cache.
- [ ] Run the tests from Task 1 plus `damage_numbers_test.gd` and `damage_number_glass_test.gd`; require unchanged visual/lifetime assertions and the new work-count bound.

## Task 3: Measure and review

- [ ] Compare the old and new handler using identical deterministic camera/label fixtures in fresh processes. Report median and p95 merge-pass time for 0, 8, 16, 32 and 64 labels; include separate non-overlap and merge-chain cases. Use 100 warm-up passes and 500 measured passes per case. Reconstruct/reset fixtures outside every timed interval, especially consumed merge chains; disable automatic processing during explicit passes. Keep temporary profiling instrumentation outside production, and disable call-count instrumentation during timing. Retain small-count measurements to expose dictionary overhead.
- [ ] Verify 32 non-overlapping labels need at most 32 rectangle calculations / 128 corner projections versus the current 528 / 2,112. Pair comparisons remain 496. Successful merges may each require one additional survivor calculation.
- [ ] Run the complete standalone test suite with isolated APPDATA, LOCALAPPDATA, EOL_TEST_ROOT and logs; record assertion failures separately from known process-shutdown crashes.
- [ ] Inspect a real rendered combat scene for merging, camera motion, total readability, expiry and frame stability. Headless checks alone do not establish visual parity.
- [ ] Review the diff for merge-order or invalidation changes. Report measured gains and any remaining cost before deciding whether a spatial grid is warranted.

## Acceptance

Behavior and visual parity pass; the projection-work bound passes; measured results are recorded without promising a particular FPS gain. Leave implementation uncommitted until requested.

## Final implementation guardrails

- The implementation must change only the handler's rectangle reuse, never `_screen_rect` geometry, `merge_number`, lifetime policy, spawn logic, or scan restart/order.
- Cache lifetime is lexical: construct it inside `_merge_screen_overlaps`, not as a member or static field. Use label instance IDs and explicit membership checks, including cached empty results.
- At entry there are N candidates and at most N-1 successful merges. Require at most N+M rectangle calculations in that invocation, where M is the successful merge count. Do not include fixture preparation in the counter. This is a work bound, not an FPS promise.
- Test failed merge with valid finite operands whose sum overflows; the two labels must survive with unchanged totals and geometry. Do not manufacture an invalid initial label to exercise this case.
- Establish a precondition that A+B's updated rectangle intersects C in the chain fixture; do not rely on text widths that happen to occur with one font or viewport. Also establish no initial A/C or B/C overlap where the scenario requires growth to trigger the last merge.
- Keep real-geometry behavior tests separate from any deterministic scan-order/work-count fixtures. Test helpers may override rectangle queries, but must not add test instrumentation to production or replace all coverage with synthetic rectangles.
- Use independent temporary user-data directories and log files for tests. Record native process exit status as well as printed PASS; the known Mantis shutdown access violation must be reported separately from assertion failures.
- If the runtime cannot provide rendered verification, explicitly record that limitation. Never claim visual parity or a measured FPS benefit from headless assertions alone.
