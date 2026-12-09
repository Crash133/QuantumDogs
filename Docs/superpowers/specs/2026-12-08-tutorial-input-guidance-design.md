# Prominent tutorial input guidance

## Intent
Help a new player understand exactly which input and action will progress the tutorial. The player requested one prominent instruction at a time, followed by a separate fix for the Mantis lunge leaving the player stuck.

## Approaches
- Show every objective with its control: easy to scan, but competes for attention.
- Show one prominent current objective: keeps attention on the next action. The player selected this approach.

## Proposed behavior
- Display a tutorial instruction panel at the top center, below the encounter heading and clear of the aiming reticle. Reuse the existing HUD visual style.
- Show the current control glyph, a clear instruction, and lesson progress such as “1 / 3”. Resolve bindings through the existing PromptGlyphs and DeviceTracker systems so keyboard, mouse, controller, and rebound inputs are represented accurately.
- Lesson 1 presents the first incomplete objective in this order: “Land a light hit”, “Land a heavy hit”, “Dodge while the enemy prepares to attack”.
- Lesson 2 presents: “Shoot an enemy with the revolver”, then “Approach a knocked-down enemy and execute”.
- Advance when the existing tutorial objective system confirms success. If an objective was completed early, skip it. Preserve existing completion rules and opportunities.
- Hide the tutorial objective checklist while this panel is active so only one instruction competes for attention. Keep ordinary combat status information available.
- Refresh on lesson changes, retries, restored progress, input-device changes, and rebinding. Hide the panel after the tutorial and when the presenter unbinds.

## Constraints and scope
Build within the existing Godot HUD and tutorial progression systems. Use scene/node tools for scene changes. Do not add pauses, new lesson gates, or forced objective ordering. Placement, wording, and progress display above are implementation proposals, not additional user requirements.

## Validation
Verify objective selection, early completion, lesson transitions, retry/restored state, and binding/device refresh. Run the game and inspect runtime errors. Inspect the panel in the running HUD for readability and overlap.

## Follow-up
After tutorial guidance, reproduce the Mantis lunge lock, trace the lunge lifecycle and movement/combat lock release, add a regression test, and fix the confirmed cause. The cause is not yet known.
