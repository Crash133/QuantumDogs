# Mantis throw native shutdown crash investigation — 2026-12-09

## Finding

`tests/mantis_throw_test.gd` can print `mantis_throw_test: PASS` and then exit with native access violation `3221225477` (`0xc0000005`). PASS verifies its gameplay assertions; it does not establish successful engine shutdown. No product fix was made by this investigation.

The parent investigation captured a first-chance access violation after PASS with CDB: an engine frame at RVA `0x3e2d181`, with `RDX=feeefeeefeef000e` (a freed-heap poison pattern). The captured stack contained engine frames and no HitManager extension frame. This establishes an invalid memory access during observed shutdown, but does not identify which earlier operation created the stale reference or prove normal gameplay is unaffected.

Debugger log: `C:/Users/USER/AppData/Local/Temp/qd-native-debug-cvpbxqtx/debugger.log`.

## Code audit

- `native/hit/hit_manager.h` stores value-only STL geometry, IDs and containers; no gameplay Object pointers. Shape-name globals in `hit_manager.cpp` are plain character pointers, not Godot Variant/StringName objects with static destructors.
- Hurtbox unregister uses consistent swap/pop and ID-to-slot updates; unknown IDs return without modification. Contact callbacks run after native stepping returns. No concrete native registry use-after-free was established.
- `Scripts/Combat/combat_testing.gd:27` overrides scenario reset and removes old enemies from their parent immediately before queueing deletion. An initial suspicion about selecting queued old targets through `get_child(0)` was therefore rejected.
- The full test frees the arena, awaits one process frame, prints PASS and calls `quit()`. Extra deferred-cleanup waits did not eliminate the crash.

## Isolated subprocess matrix

Every invocation had separate fresh directories for `APPDATA`, `LOCALAPPDATA` and `EOL_TEST_ROOT`, plus a separate `--log-file`. Python `subprocess.run` captured the native process return code directly. All listed runs printed their PASS marker.

| Variant | Native exit codes | Crashes |
| --- | --- | --- |
| Full baseline, first matrix | `0xc0000005`, `0` | 1/2 |
| Await process frame after every scenario reset | `0`, `0xc0000005` | 1/2 |
| Two extra process frames after final arena deletion | `0`, `0xc0000005` | 1/2 |
| Instantiate HitManager, register one hurtbox, quit | `0`, `0` | 0/2 |
| Instantiate CombatTesting, run 120 physics frames, free, quit; no hits/resets | `0`, `0` | 0/2 |
| Scenario-reset sequence and drone respawn, no hit resolution | `0`, `0`, `0` | 0/3 |
| First throw and mid-air uppercut, no scenario resets | `0`, `0`, `0` | 0/3 |
| Full baseline, contemporaneous with last two variants | `0`, `0`, `0` | 0/3 |

The last baseline also stopped reproducing, so the decomposition does not isolate a cause. Small clean samples do not exonerate native lifetime, resource ownership, scenario resets or gameplay behavior.

Exact scripts and logs are retained outside the repository:

- `C:/Users/USER/AppData/Local/Temp/qd-mantis-matrix-2z6ax0n1/`: `baseline.gd`, `reset_flush.gd`, `end_flush.gd`; per-attempt folders `<variant>0` and `<variant>1` contain `godot.log` and `stdout.log`.
- `C:/Users/USER/AppData/Local/Temp/qd-mantis-minimal-o1ld4bvu/`: `native_only.gd`, `scene_only.gd`; corresponding two attempt folders contain both logs.
- `C:/Users/USER/AppData/Local/Temp/qd-mantis-isolate-6rwq_rk1/`: `resets_only.gd`, `hits_only.gd`, `baseline.gd`; corresponding attempt folders numbered `0` through `2` contain both logs.

The hits-only script retains the original test through its first throw/uppercut checks and then appends the original arena cleanup. The resets-only script keeps original arena/player setup, resets through common/elite/common, manually replaces enemies with a drone, waits 100 physics frames, resets common again, waits another 100, and runs original cleanup. Exact variants are the retained files above, not inferred replacements for the repository test.

## Reproduction

Run the following Python from `C:/Dev/QuantumDogs`. Set `script` to any retained variant above, or the original test. Each run creates isolated user directories and captures the unsigned native Windows status.

```python
import os
import pathlib
import subprocess
import tempfile

script = pathlib.Path("C:/Dev/QuantumDogs/tests/mantis_throw_test.gd")
exe = "C:/Users/USER/AppData/Local/godai/engines/4.7.2-stable/Godot_v4.7.2-stable_win64_console.exe"
diag = pathlib.Path(tempfile.mkdtemp(prefix="qd-mantis-repro-"))
env = os.environ.copy()
for key in ("APPDATA", "LOCALAPPDATA", "EOL_TEST_ROOT"):
    directory = diag / key
    directory.mkdir()
    env[key] = str(directory)
result = subprocess.run(
    [exe, "--headless", "--path", "C:/Dev/QuantumDogs",
     "--script", str(script), "--log-file", str(diag / "godot.log"),
     "--quit-after", "1800"],
    env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    text=True, timeout=60,
)
(diag / "stdout.log").write_text(result.stdout)
print(hex(result.returncode & 0xffffffff), diag)
```

## Working-state limits

Another agent was editing presentation and UI code concurrently. Before the final resets-only/hits-only matrix, tracked differences existed in `enemy_weakening_indicator.gd`, `combat_hud_presenter.gd`, `front_end_controller.gd`, `options_controller.gd`, `run_ui_bridge.gd` and `health_display.gd` (47 insertions, 19 deletions at that observation). The parent reports its earlier CDB capture used the earlier baseline before these fixes. Results across those working states must not be treated as a controlled before/after comparison or attributed to one change.

`Docs/` and `tests/` are locally ignored through `.git/info/exclude`; this investigation did not alter exclusions. This report and temporary diagnostics require explicit inclusion if they are to be preserved in version control. Temporary files may be removed by normal OS cleanup.

Next decisive evidence is symbol attribution of the captured engine frames and the destroyed object/resource type. A confirmed failing lifecycle reproducer is required before selecting a product fix.

## Follow-up complete-suite validation

The parent ran all 45 standalone test scripts with independent temporary APPDATA, LOCALAPPDATA and EOL_TEST_ROOT directories after the authorized UI fixes. 44 exited cleanly without logged assertion/script errors. `mantis_throw_test.gd` again printed PASS and exited `3221225477` (`0xc0000005`), with no assertion errors. This confirms the UI changes did not reliably eliminate the native fault. Suite results: `C:/Users/USER/AppData/Local/Temp/qd-audit-fixes-suite-4xrb0l8h`; per-test progress/results snapshot: ignored `native/hit/build/audit-fixes-verification.json`.
