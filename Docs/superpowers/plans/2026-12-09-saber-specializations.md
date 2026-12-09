# Saber Specializations Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans in the current checkout.

**Goal:** Implement the user's approved Saber overhead guard-break and animation-following Storm contact, preserving the remaining Saber kit.

**Architecture:** Author a narrow actor-relative guard-break profile and use the existing weapon marker for Storm's swept blade capsule. Keep reaction impulses in the committed actor frame and charged plasma in its existing forward firing frame; collision geometry must not redirect either. Reuse native swept contacts and per-swing hit-once sets.

**Tech Stack:** Godot 4.7, GDScript, existing native hit manager and Saber rig.

**Spec:** `Docs/superpowers/specs/2026-12-09-saber-combo-audit.md` plus user approval: “sound good”, scoped “saber wise”. Focused overhead armor-opening cut; Storm follows its animated sweep. Keep light chain, Swipe Rise, charge-after-five-started-attacks signature, 14 base damage, heat, combo windows, reactions and zero routine hit-stop.

## Details
- Up Slash retains its stable node ID; display as Overhead Cut. Narrow capsule radius 0.28 m, length 1.8 m. Use existing 24-tick flinch and `interrupts_armor`; preserve 1.5 m/s impulse and 14 damage.
- Storm keeps both pushback/slam branches and their original timing. Contact follows existing `primary` marker: capsule segment length 0.5 m, radius 0.2 m, centered 0.35 m along blade-local +Y and rotated so its Z axis lies along the blade. Mounted blade measured about 0.7 m long in world space. No new scene nodes are required.
- Real active Storm samples cross the front from right to left; this is a swept blade contact, not a guessed 360-degree ring. Imported rig faces +Z, so test fixtures orient ModelPivot using the production facing rule.
- Capture a melee reaction basis separately from marker geometry. Marker-following contact must not rotate the authored pushback/slam velocity.
- Charged plasma retains forward actor chest/0.9 m spawn pose and attack direction when the melee hitbox follows the blade.

## Tasks
- [x] Write/run a failing real-scene regression for focused guard-break, closed elite opening, Storm off-axis contact with untouched opposite side, pushback direction, single damage per target, unchanged plasma aim/count/reaction.
- [x] Author profiles/specs and use shared actor pose/captured reaction frame for marker melee and plasma transport.
- [x] Confirm sandbox Reset also clears any live plasma flight; add a focused regression if current reset retains them.
- [x] Fix the contact accent for the descending overhead cut to fall rather than rise.
- [x] Run full suite, inspect the specialized attacks in CombatTesting, request a read-only review, and record results.

## Review Focus
- Animated marker orientation cannot leak into knockback or plasma direction.
- Native sweeping cannot hit a target twice in the same swing, including retired trails.
- Missing markers fail closed without falling back to broad actor contact.
- Plasma charge, piercing, lifetime and copied reaction stay intact.
- Other Saber nodes and other weapon behavior remain as authored.

## Verification notes
- Watched the new regression fail against the original wide contact, closed armor, missing swept contact and retained plasma flight. All behavioral checks pass after implementation.
- Isolated a shutdown warning to the test fixture's direct static class reference for runtime lookup. Two diagnostic variants (direct runtime and lookup using the loaded weapon config's Script) exit cleanly; switched to the latter, preserving the real production lookup and assertions. No production cleanup workaround was added for this warning.
- Read-only review found no Important/Critical issues. It checked reaction direction capture, plasma lane/reaction preservation, marker failure behavior, descending effect orientation and projectile reset.
- In-game Storm check: off-axis target at (-1.35, 0, -0.65) loses exactly 14 HP; knockback remains (0, 0, -6) while blade contact is marker-following. Screenshot inspected at 1152x648; time scale remains 1.
- In-game original Swipe 1 -> heavy branch still resolves stable ID Up Slash, displays Overhead Cut, damages a grounded elite for 14, and applies 0.4 s of flinch through its armor opening. Runtime stderr clear. Game stopped and temporary MCP project settings restored.
- Final full suite: 24 passed, zero failures, script errors or shutdown leak warnings. `git diff --check` clean. No further commit requested; changes remain in the current checkout.
