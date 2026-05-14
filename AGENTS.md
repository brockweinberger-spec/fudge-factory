Fudge Mutant Idle
Incremental clicker game built in **Godot 4.6.1**. centered on collecting and feeding fudge to animals, spreading pathogen and giving the player resources to exchange for cash or feed to the creature, granting upgrades to more efficiently gather resources or spread pathogen.

---

Input
- Primarily mouse-only. The only keyboard input is the Esc key, which toggles the options menu or closes an open modal.
- Do not add any other keyboard input unless explicitly instructed.

Code output
- New functions, systems, or non-trivial blocks need a short comment describing what they do and why.
- Timers: Use real seconds (process time / tweens), not frame counts. Time does NOT advance while the app is closed.
- Scene (.tscn) changes: when in planning mode, ask the user if it is desired to have you directly create/edit .tscn files in code, or instead to provide a step-by-step manual editor guide (node types, inspector settings, anchors, mouse filters, etc.) for the user to complete.

Workflow
- When in planning mode and/or working on complex tasks, break them out into a series of logical, sensibly arranged steps. Before making the plan, ask me any questions you need to about the state of the game, or any small or large aspects of the task we are targeting.
- Make the name of the plan.md descriptive of the task planned to be completed
- When a plan has numbered steps (e.g. steps 1–5), ask the user if it is preferred to complete all steps when instructed to do so, or to complete one step at  a time and wait for confirmation before starting the next.

When the task is completed, do the following (in order):
  - Check for and remove/edit any comments that are now stale/inaccurate 
  - git commit (do not ask for permission to stage or commit to git, just do it)
  - provide a diff for all changes made, as well as a summary of any actions taken during the course of the task which are not reflected in the diffs. 

---

Architecture
- `scripts/GameState.gd` — single shared run-state autoload. Owns tuning knobs, runtime totals, and every transactional helper (resource, feed, sell, wallet capacity, satiety). UI reads via signals and getters and never mutates GameState directly.
- `scenes/main.gd` — scene orchestration. Spawns and wires actors (doors, animals, fudge, resources), binds UI, and routes input to GameState.
- Focused subsystem scripts handle larger features (e.g. the upgrades tree under `scripts/upgrades/` has its own defs/registry/service/view). New large subsystems follow this pattern instead of growing `main.gd`.

Upgrade tree
The upgrade tree lives under `scripts/upgrades/`: `upgrade_defs.gd` declares authored node/effect data, `upgrade_registry.gd` normalizes and exposes it, `upgrade_service.gd` validates costs/prereqs and applies ranks through `GameState`, and `upgrade_tree_view.gd` / `upgrade_tree_node_widget.gd` render the overlay.
Visible nodes, connector lines, outlines, and faces relay ownership, prerequisite path state, affordability, and tracking with white/grey/red/green/purple styling; right-click tracking stores one target in `GameState`, pulses/jiggles when it becomes buyable, and mirrors reminders between the HUD button and tree node.

Actor model
Movement is shared across actors; fudge interaction is species-parallel. When changing pathing, feeding-area entry/exit, wander routing, or
movement state machines, work through shared actor helpers. When changing how minion rats claim / carry / drop / deliver / switch eat-vs-transport, edit that's minion-specific runtime logic in `main.gd` with `GameState` supplying the tunable knobs and signals.

- **Wild rats** — enter automatically, eat loose fudge, leave cheese crumbs. Bail out if a minion rat has already claimed the target fudge.
- **Minion rats**  — job priority: 1) transport fudge to container, 2) pick up loose resources, 3) eat fudge if container is full, 4) wander.
  - Resource pickups respect wallet capacity.
  - sub types: standard minion rats, minion rat mutants (MRMs), & Minion Rat Kings (MRKs). Each has subtype-specific size, mouth anchors, move-speed/eat-time tuning. All three share the same core minion job system, though only MRMs and MRKs can transport super fudge, and only MRKs can transport mega fudge. 
- **Trad animals** (trash panda, more later) — spawn up to a species cap, assigned a home side (left/right) with occasional center excursions. Eat from the container (not loose fudge) up to their eat capacity, drop species-specific resources into the Feeding Area upon reaching that animal's eat capacity, grant 1 pathogen on exit when eat capacity full.
  - Super and mega variants of each trad animal species exist, having distinct Gamestate tunables such as move speed, eat capacity, resource type dropped, etc.

Fudge Types
- Regular Fudge is the standard fudge: worth 1, spawnable normally, edible by wild/minion rats, and directly transportable into the container by all minion rats. In code, it uses the default single-fudge path.
- Super and Mega Fudge are larger special variants worth 5 and 25 regular fudges. Wild rats ignore them, and dropping them on the container converts them into regular contained fudges plus overflow if needed.

Chum button: Cycles through unlocked chum types. The active chum type changes the trad animal spawn table, increasing or balancing the chance that certain trad animals spawn when a trad animal spawn happens. Chum: None uses the normal base spawn weights. Most of the chums have a toggleable V2 mode, which prioritize their matching trad animal species as the next fresh feeder (on a cooldown), also forcing that species on the next natural spawn if none are present already.

Resources
Can be clicked by the player or picked up by minion rats, at which point the resources chart gains an entry for that resource (showing resource name, quantity held, sell button, feed button, automation toggles). Helper functions are implemented for adding money, formatting money for UI, adding satiety, checking whether a resource wallet can accept more. 
- Resource pickups respect wallet capacity.
- Super and mega variants of each resource exist, granting more of that resource per pickup

Feeding Area object overlap
Objects in the Feeding Area are tracked in `_feeding_occupants`. Passive objects (fudge, dropped resources) bounce off each other: if one lands on another, the newcomer tweens to a nearby unoccupied space. Active objects (rats, trad animals) don't trigger or check overlaps.

Satiety:
Multi-tier progression. Satiety is gained from the feed / auto-feed buttons per resource (not from animals eating). When a tier fills,
the bar locks and feeding disables; the player clicks the bar to claim that tier's reward and advance to the next tier.

Pathogen:
Multi-tier progression. Pathogen is gained from animals who have fully filled their fudge capacity exiting the scene. Per each tier, there is bespoke text shown to the player on mouse-over tooltip. Filling pathogen is the end goal of the game. 

---

UI elements
- Door (top center): click to knock; enough knocks spawns a fudge
- Resources chart (right): per-resource row with amount, sell/feed buttons, and auto-sell/auto-feed toggles
- Upgrades button: opens a full-screen skill-tree overlay
- Cash readout: total player money
- Pathogen meter: multi-tier filling bar
- Satiety meter: multi-tier filling bar
- Container: drag-and-drop target for fudge; trad animals eat from here
- Feeding Area: large central play space. Made of multiple rects; absorbs window stretch while other UI stays static
- Phone screen (placeholder, not yet in game): news/flavor updates
- Options button: minimal options menu
- Chum button: cycles active chum type, tooltip displays current chum table
