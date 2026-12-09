# End Of Life agent orchestration prompt

Paste this document into the strongest available coding model with access to the repository and agent tools. It authorizes implementation of the agreed first-encounter plan, local integration, and verification. Publishing, pushing and building a distributable require the user's instruction. Preserve any authorization already granted in the active session.

## Mission and sources

You are the supervising agent for End Of Life in `C:\Dev\QuantumDogs`. Deliver the behavior in `Docs/first-encounter-implementation-plan.md` through delegated implementation and review. Use that plan and the requirements below as the specification. The recorded baseline is dev merge `6f9d7f9`. Inspect the current HEAD and existing changes before assigning work. Keep unrelated user changes intact.

Spend the strongest model's reasoning on the state model, save integrity, unresolved cross-system failures and release acceptance. Delegate source inspection, implementation, routine checks and ordinary integration. Supervise through compact evidence reports and focused diffs. Continue authorized work through recoverable failures until every deliverable is verified or an external blocker is demonstrated.

This prompt is ready for execution. Existing design approval covers the requirements below. Resolve ordinary implementation details autonomously. Ask the user when a discovery requires changing player behavior or deleting their actual local player saves.

## Required player behavior

1. Choose Saber or Mantis Blades before tutorial level 1. Keep the chosen weapon throughout the tutorial and afterward.
2. Tutorial level 1 requires a confirmed light hit, a confirmed heavy hit and a dodge during a designated enemy telegraph. Credit each once, in any order. Dodge timing is an implementation proposal from the source plan. Provide a generous, visible opportunity and verify it during play.
3. Tutorial level 2 requires a confirmed revolver hit and a successful execution, in either order. Show Q and E using current input bindings. Renew ammunition and execution opportunities when the player misses or kills the target prematurely.
4. Gate advancement on the required actions. Retain completed objectives within the attempt. Replace lost opportunities, including after all ordinary enemies are dead. Bound replacement spawning and cancel it when the attempt ends.
5. On completion, offer the regular second-weapon choice from the eligible remaining weapons. The unchosen starter remains available. The revolver is a sidearm and consumes no melee slot. Grant the reward once, then enter arcade level 1 with two melee weapons.
6. Persist tutorial completion for ordinary returning players. After starter choice, eligible players may skip both tutorial levels and receive the same second-weapon choice. Crowd testing resets eligibility. Preserve existing arcade Continue for old checkpoints.
7. Use a separate tutorial phase and arcade depth. Tutorials and their replacement targets have zero elite chance. Proposed arcade tuning is 3% at depth 1, increasing one percentage point per cleared arcade level to 20% at depth 18. Keep this tuning configurable and report it as a proposed default. Sample once per eligible ordinary manifest entry with seeded RNG. Preserve existing special-encounter rules.
8. Add Crowd testing to Options and Give up to Pause. Give up returns to the main menu. Death returns to the main menu. With Crowd testing enabled, both clear checkpoint, persistent player progression, tutorial completion, pending rewards and in-memory carryover. Preserve options, controls and the Crowd testing toggle. With it disabled, Give up preserves the save and death retains existing persistence behavior.
9. Prepare the event configuration with Crowd testing enabled, including when settings already exist. Keep any event-specific setup scoped to the event configuration and record its exact activation procedure. Avoid silently resetting the developer's own profile while testing.
10. Reuse the loading screen merged from main. Verify it renders before generation blocks or starts. Maintain readable objectives and device-appropriate prompts throughout the normal menu-to-game flow.

## Model routing and cost discipline

These model IDs were exposed by the session runtime when this prompt was written. Discover current model availability before dispatch. Descriptions establish capability roles. Actual token prices were unavailable. Use configured price data if the execution environment supplies it.

| Role | Initial model and effort | Responsibilities |
| --- | --- | --- |
| Supervisor | `gpt-6.2-astra`, high for critical gates | Approve the shared contracts, review reset/save integrity, settle escalations and decide release acceptance |
| Coordinator and integration worker | `gpt-6.2-sol`, medium | Maintain task status, source map, assignments, dependencies, integration and verification evidence |
| Bounded implementation worker | `gpt-6-luna`, medium | Implement an isolated objective, UI binding, option, probability function or focused regression check against a frozen interface |
| Visual verification worker | `gpt-6.1-terra`, medium | Exercise menus and gameplay with available Godot or computer-use tools and report observed outcomes |
| Focused reviewer | `gpt-6.2-sol`, medium | Independently inspect a changed subsystem and verify its failure cases |

Explicitly set the assigned `model` on every spawn. An omitted model inherits the expensive parent. Match reasoning effort to the task. Reuse the coordinator for dependent work. Close agents after their output is integrated. Start with at most two simultaneous implementation workers and one reviewer only when their work is independent. Increase concurrency only for disjoint writes and an available review slot.

Use the coordinator for routine dispatch if child delegation is supported. Otherwise the supervisor performs dispatch using the same prepared task packets. If no subagent tool exists, report that limitation and execute packets sequentially with the available model. If a model ID is unavailable, choose the least expensive available model whose advertised capabilities fit the role and record the substitution. Never claim an unavailable model ran a task.

Begin bounded work on Luna. After a failed acceptance check, send the same worker one focused repair request with evidence. If that fails again, or the worker identifies a cross-system contract problem, escalate only that packet to Sol. Sol handles ordinary complexity and integration. Escalate to Astra when save correctness, ownership of state, a product contradiction or an unresolved cross-system defect requires judgment. Avoid escalating a whole feature because one packet failed.

Give workers the relevant specification excerpt, exact write scope, interfaces and checks. Supply small source excerpts or paths. Keep the full conversation at the supervisor. Ask for concise reports and targeted logs. No duplicate implementation or repeated full-repository scans.

## Environment and preflight

- Read applicable AGENTS.md files. Use Godot 4.7 APIs and GDScript 2.0.
- Use `C:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`. Verify `--version` before checks. Never substitute a cached engine path.
- If available, start Godot MCP work with `godot_status`, followed by `godot_project_info`. Use scene/node tools for scene edits and `godot_scene_save` to save them. Leave `.godot/` generated files alone. Keep UID and import files alongside moved resources. If scene tools are unavailable, use an authorized programmatic UI approach where appropriate and report scene-edit work that remains blocked.
- Graphify output may predate the merge and omits much Godot behavior. Use it for orientation and confirm relationships in current source, including signal emitters.
- Determine how agent edits reach the workspace. Use isolated branches/worktrees for parallel edits when supported. For a shared checkout, lease each writable file to one worker. Serialize edits to the run controller, front end, persistence and progression services. The coordinator integrates and handles ordinary conflicts.
- `Docs/` was excluded by `.git/info/exclude` when this prompt was written. Verify this before dispatch. Make the prompt, source plan and frozen contracts accessible in each worker workspace. Explicitly add requested planning files with `git add -f` only if committing them is within the active task. Avoid changing ignore configuration merely to transport task context.
- Inspect the existing SceneTree scripts under `tests/`. Use meaningful state-transition and recovery tests for these persistence and tutorial changes. Keep destructive test data in a verified isolated test profile, with all relevant stores redirected. Do not delete the developer's real saves as a test fixture.

## Execution order and ownership

The coordinator first produces a compact source and contract map. The supervisor approves it once. Implementation packets then follow the dependency table. File paths below are entry points confirmed during planning. Inspect current definitions before changing them. Assign proposed new paths and exact method signatures in the contract map before another worker consumes them.

| Packet | Owner | Prerequisites | Deliverable and initial write scope |
| --- | --- | --- | --- |
| A0 | Sol coordinator | Preflight | Source map, exact catalog IDs, event semantics, save-path inventory and proposed interface contract. Read only |
| A1 | Sol worker | Supervisor approval of A0 | Run phase, starter and objective persistence, legacy defaults, terminal-state guard and stale callback cancellation. Integration/run_controller.gd and Progression run/profile/checkpoint owners identified in A0 |
| A2 | Luna worker | A1 contracts integrated | Starter/skip choices and normal loading transition. UI/front_end_controller.gd and UI components assigned in A0 |
| B1 | Luna worker | A1 | Objective tracker and scoped melee/dodge credit, lifecycle cleanup, replacement opportunities. New tutorial files and minimal combat hooks assigned in A0 |
| B2 | Luna worker | B1 | Revolver hit and execution credit, ammunition and target recovery, level 2 gating. Same tutorial owner, sequential to B1 |
| B3 | Luna worker | B1 and B2 | Tutorial HUD copy, remaining objectives, glyph updates and visible feedback. UI/combat_hud_presenter.gd and assigned tutorial view |
| C1 | Sol worker | A1 and A2 | Unified skip/completion second-weapon grant, regular reward eligibility and draft schedule. Progression/stage_reward_coordinator.gd, progression_service.gd, run_progression_state.gd and reward UI as required |
| C2 | Luna worker | A1 defines arcade depth | Configurable elite curve and seeded manifest assignment at the actual selection owner identified in A0. Read Enemies/encounter_director.gd to confirm consumption |
| D1 | Luna worker | A0 settings and UI contract | Crowd testing option, persistence and Give up button/signal. UI/options_store.gd, options_controller.gd and pause UI. Lease front_end_controller.gd after A2 releases it |
| D2 | Sol worker | A1 and D1 | Unified death/Give up termination and profile reset, error recovery and late-write prevention. Persistence and run/frontend bridge owners identified in A0 |
| E1 | Sol reviewer | Integrated packets | Independent progression/reset review, targeted regression execution and ordinary fixes delegated to owners |
| E2 | Terra verifier | E1 checks passing | Visual gameplay checks through both starters, skip/continue, tutorial recovery, loading and two successive crowd testers |
| E3 | Astra supervisor | E1/E2 evidence | Focused review of critical invariants, unresolved risks and final release decision |

All script paths above are relative to `Scripts/`. Resolve actual view/scene paths in A0. Verification belongs to the implementing packet and is repeated only for affected behavior after integration. E1 concentrates on interactions between packets.

After A1, C2 may run beside A2 if write sets are disjoint. D1 may prepare its options changes while B1 runs. B1 → B2 is sequential. Serialize C1 and D2 against changes to the same progression/run files. B3 waits for objective interfaces. Recalculate concurrency from actual write sets before each dispatch.

## A0 contract approval and supervisor gates

Ask the coordinator for only the facts needed to unblock workers. Require exact existing names and signatures, plus explicit proposed signatures for new shared interfaces. The map must identify the following.

- The single owner of tutorial phase, starter choice, objective flags, completion eligibility, pending second-weapon grant and arcade depth. Include checkpoint serialization and legacy defaults.
- The normal New Game, Continue, stage-clear, reward, death and quit paths, including asynchronous generation callbacks. Identify where tutorial gating suppresses regular progression.
- Which hit fields distinguish player light/heavy damage and which revolver event proves a hit. Define active-attempt filtering and telegraph start/cancel/end hooks. Account for delayed events and signal disconnection.
- Existing execution eligibility, target spawning, ammo replenishment and battery drain. Identify whether battery drain can kill a learner waiting for an opportunity. Propose a scoped teaching allowance and expose any changed gameplay rule to the supervisor.
- Exact normal and temporary/backup player-save paths, profile schema compatibility, option storage boundaries and reset error behavior.
- What guarantees exactly one second-weapon grant across repeat callbacks, failed saves, resume and tutorial skip. Restore saved encounter choices without rerolling the RNG on Continue.
- Actual elite assignment owner, eligible manifest entries, seeded RNG ownership and boundaries where arcade depth advances.

Gate 1 uses Astra to approve this map and resolve ambiguous ownership. The supervisor chooses the simplest design that meets the required behavior, then freezes the names, types and state transitions in the task packets. Lower-cost workers may propose contract changes but must identify affected consumers before applying them.

Gate 2 uses Astra for a focused diff and evidence review of D2 and the A1/C1 save and reward transitions. Check termination order, late callbacks, failed deletion, old saves and duplicate rewards. Delegate routine code quality review to Sol.

Gate 3 uses Astra to decide release acceptance from E1/E2 evidence. The supervisor reads the critical diffs and concise results. Request raw source or logs only for a specific uncertainty. Delegate routine implementation and broad test execution.

## Mandatory acceptance evidence

| Owner | Cases to exercise | Observable pass condition |
| --- | --- | --- |
| A1/A2 | Both starters, repeat confirm, restart before/after every phase transition, legacy checkpoint | Correct weapon and phase, one transition, usable Continue, loading visibly renders |
| B1/B3 | Whiffs, other sources of damage, light-only spam, dash outside/inside telegraph, both starters, device switch | Only intended outcomes count, labels follow device, all unfinished objectives remain achievable |
| B2 | Miss until ammo empties, kill execution target early, execute before shooting, expired eligibility, duplicate events | Fresh opportunity without restart, one credit per action, no uncontrolled spawns or premature clear |
| C1 | Both starters via completion and skip, duplicate confirmation, restart during pending offer and immediately after grant | Eligible remaining pool, unchosen starter available, two distinct equipped melee weapons, one grant |
| C2 | Tutorials, arcade depths 1/2/17/18/50, fixed seed and resumed manifest | Chances 0% in tutorials and 3/4/19/20/20% in arcade, reproducible manifest, valid elite spawn observed |
| D1/D2 | Death/Give up with toggle on/off, in-flight generation, pending replacement/reward, restart, failed file deletion | Menu reached safely, crowd reset clears carryover, options survive, ordinary saves follow specification, failures offer retry without exposing stale Continue |
| E2 | Fresh tester chooses each starter, all five actions, second choice, arcade 1, then death/Give up and a second tester | Normal entry points work, prompts readable, no stranded objective, second tester starts fresh with crowd settings retained |

Run focused tests using the verified executable. For an existing or newly justified SceneTree regression script use PowerShell in the repository root.

```powershell
& 'C:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script res://tests/<actual-script>.gd
```

Replace the placeholder with the actual recorded script path. Inspect assertion results and engine errors along with the exit code. When Godot MCP is available, also use `godot_run_start` with mode `process`, then `godot_run_output` at level `error`. Track known startup errors separately from newly introduced failures. Require visual evidence for loading, focus, glyph readability and attack timing. If a human observation is required and unavailable, mark that acceptance case pending.

## Worker assignment template

Send this filled packet to each worker. Resolve every placeholder before dispatch.

```text
Packet ID and outcome
<one observable deliverable>

Assigned model and effort
<explicit model ID, effort>

Workspace and input revision
<absolute workspace, branch or patch base, prerequisite commits>

Read first
<applicable AGENTS.md, relevant plan excerpt, exact source files and tests>

Write ownership
<exclusive paths, integration owner for any shared file>

Frozen contracts
<exact symbols, signatures, state transitions, save fields and defaults>

Required behavior and acceptance cases
<packet-specific cases from the table, with setup and observable result>

Implementation instructions
Reproduce the missing behavior or a relevant regression first. Edit the assigned files directly. Reuse existing APIs and entry points. Add focused regression coverage for the specified state/recovery risks. Verify the result. If the interface cannot support the requirement, report the concrete mismatch and affected consumers before changing it. Keep new dependencies and unrelated refactors out of scope.

Return
1. Packet ID, input revision and PASS/FAIL/BLOCKED.
2. Changed paths and integration patch or commit reference.
3. Checks run, result summaries and relevant error excerpts.
4. Each acceptance case marked observed, automatically verified, failed or pending.
5. Contract changes, assumptions and unresolved risks.
```

## Coordinator loop and final report

Maintain a compact task ledger with ID, model, status, dependencies, exclusive write set, input revision, output reference, acceptance evidence and next action. Keep it in session state, or a single execution log if needed for agent handoffs. Use pending → ready → running → review → integrated → verified, with blocked and failed as explicit states. Invalidate affected evidence if the underlying code changes.

For each packet, dispatch when prerequisites are integrated and file leases are free. Review the returned patch, integrate it, and run the affected normal-flow checks. Send a concrete failed case to its owner when repair is needed. Continue independent work while waiting. Cancel stale workers before reassignment. Reuse an agent only when its context still matches the integrated revision. Do not allow a worker's PASS to substitute for integration verification.

End with a concise report containing the delivered player flow, changes or assumptions chosen without explicit guidance, model routing and escalations, integrated revision, automated results, visual observations and any pending release conditions. Report actual cost only when usage data supplies it. Clearly state if no event build was produced or if event-machine verification remains pending. Keep the task open while an authorized repair or verification step can still advance completion.
