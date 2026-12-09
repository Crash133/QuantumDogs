# Tutorial Input Guidance Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans to implement task by task. User approved implementation in this session.

**Goal:** Show one prominent binding-aware tutorial instruction and then fix the Mantis lunge movement lock.

**Architecture:** Keep progression authoritative in RunController. Build a small runtime HUD panel managed by CombatHudPresenter, reusing InputPromptRow for device-aware binding icons. Diagnose the Mantis ability lifecycle independently and fix its movement ownership at the source.

**Tech Stack:** Godot 4.7, GDScript 2.0, existing SceneTree regression scripts.

**Spec:** Docs/superpowers/specs/2026-12-08-tutorial-input-guidance-design.md

## Global Constraints
- Preserve existing objective completion rules and allow early completion.
- Use existing bindings, device tracker and HUD style.
- Do not hand-edit scenes or generated caches.

## Review Focus
- Restored or out-of-order objectives select the first incomplete instruction.
- Rebinding and device changes refresh the displayed control.
- Retries, lesson changes, and leaving the tutorial clear stale UI.
- The instruction stays clear of the encounter heading and reticle.
- Lunge completion, combo chaining, cancellation and target loss restore normal movement when the attack ends.

### Task 1: Prominent tutorial instruction
**Files:** Modify Scripts/UI/combat_hud_presenter.gd; create Scripts/UI/tutorial_instruction.gd; update tests/tutorial_hud_test.gd.
**Interfaces:** Consume RunController.get_tutorial_objectives(), progression phase, PromptGlyphs and InputPromptRow.refresh(device). Produce a TutorialInstruction panel with present(phase, mask, device) and refresh_binding(device).
- [x] Add tests/tutorial_instruction_test.gd covering one instruction, progress, early completion, lesson changes, retry, rebinding, controller change, arcade hiding, and unbind cleanup. Observed failure before implementation.
- [x] Implement the runtime panel and presenter wiring. Hide ordinary command rows only while a tutorial phase is active. Keep combat status.
- [x] Run tutorial tests and inspect the running HUD. Use a 160px top offset to clear the existing vitals/encounter block.

### Task 2: Mantis lunge lifecycle
**Files:** Scripts/Combat/mantis_signature_lunge_runtime.gd and tests/mantis_lunge_release_test.gd, with host changes only if investigation proves necessary.
**Interfaces:** Consume WeaponAbilityRuntime.tick(node, tick, hitboxes), attack_started(node), cancel_movement(), movement_intent(position, delta).
- [x] Reproduce leftover movement ownership after a completed Lunge with real player/controller/ability components. Regression failed for arrival, blocked routes, lost targets and chaining; cancellation already worked.
- [x] Release signature movement ownership when its owning combo node ends. Preserve target priming and normal cancellation behavior.
- [x] Run focused regression scripts and all 17 project regression scripts in isolated user data: zero failures. Launch through Godot MCP and inspect errors.

### Additional user requirement: Style requires landed hits
- [x] Add tests/style_landed_hits_test.gd and observe failure for noncontact actions, incoming hits, missing provenance and payout accounting.
- [x] Accept only hit_landed action definitions and confirmed player hit provenance. Preserve damage penalties.
- [x] Regression passes; included in the full 17-script suite.

## Review and verification
- Read-only independent review found no important issues in the tutorial, lunge or style changes.
- The full suite caught a pre-ready HUD refresh issue; build instruction children in _init and defer parent sizing to _ready. Existing tutorial_hud_test now verifies that the rebound tooltip retains its objective condition.
- All 17 regression scripts passed with isolated APPDATA and EOL_TEST_ROOT, including full first-encounter recovery.
- No scene files were edited. Temporary Godot MCP project configuration will be restored after runtime verification.

## Execution notes
Continue in the existing feature/first-encounter checkout so the user can run the changes directly. No new dependencies or scene-file edits are required. The MCP version exposes godot_run and godot_game_logs rather than the requested godot_run_start/godot_run_output names; use those available equivalents. godot_status is unavailable.
