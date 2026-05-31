Feed Me
Incremental creature-feeding game built in **Godot 4.6.1**. The live loop is: plant seeds, grow crops, fatten prey, feed fattened prey to the creature, collect creature-dropped resources, sell resources, buy upgrades.

---

Input
- Primarily mouse-only. The only keyboard input is the Esc key, which toggles the options menu or closes an open modal.
- Do not add any other keyboard input unless explicitly instructed.

Code output
- New functions, systems, or non-trivial blocks need a short comment describing what they do and why.
- Keep comments current and concise. Mark retained old-loop code as dormant legacy only when that context is necessary.
- Timers: Use real seconds (process time / tweens), not frame counts. Time does NOT advance while the app is closed.
- Scene (.tscn) changes are allowed unless the user says otherwise.

Workflow
- For complex tasks, break work into logical steps and ask for input as needed.
  - Also, when in planning mode, before making the plan, ask me any questions you need to about the state of the game, or any small or large aspects of the task we are targeting.
- When the task is completed, check stale comments, commit, and summarize the diff plus any non-diff actions.
  - When you commit, also include any unstaged changes unrelated to the task.
  - name the commit something relating to the task completed and/or the contents of the commit

Multi-agent Git workflow
- The GitHub remote is `origin` at `https://github.com/brockweinberger-spec/fudge-factory.git`.
- Do not run multiple coding agents in the same checkout. Use one branch and one worktree per agent/task.
- Keep the main checkout at `C:\Users\Brock\OneDrive\Desktop\FF\fudge-factory`; put agent worktrees under `C:\Users\Brock\OneDrive\Desktop\FF\fudge-worktrees`.
- Start each agent branch from the latest `origin/master`, commit before handoff, push the branch, and use a PR/review before merging to `master`.
- Before continuing long-running work, fetch and merge or rebase the latest `origin/master` into the agent branch so conflicts are resolved in that branch.

---

Architecture
- `scripts/GameState.gd` - shared run-state and tuning source. Owns cash, resources, wallet caps, satiety tiers, seed/crop/prey/creature tuning, upgrade-applied modifiers, and transactional helpers. UI reads via signals/getters and never mutates state directly.
- `scenes/main.gd` - scene orchestration. Wires HUD/options/upgrades/resources, creature resource drops, passive-object placement/avoidance, and bone-slave handoffs.
- `scripts/gameplay/creature.gd` - visible creature, creature area, prey drop target, satiety tooltip, growth claim/reward bar.
- `scripts/gameplay/crop_field.gd` - seed button output, loose seed placement, crop plots, crop growth, crop capacity, crop tooltips, prey crop reservations, and the bone-slave planting API (plantable-plot queries, `plant_seed_in_plot`) plus loose-seed lifecycle signals relayed to the bone slave director.
- `scripts/gameplay/prey_director.gd` / `prey_animal.gd` - prey spawning, staging wander, crop assignment, eating, fattened exit, drag-feed handoff, and cleanup.
- `scripts/gameplay/resource_drop_director.gd` and `scripts/resource_collectible.gd` - creature-produced resource drops, click collection, wallet-cap checks, and bone-slave collection handoff.
- `scripts/gameplay/bone_slave_director.gd` - bone slave worker loop: population sync to cap, seed-area entry, obstacle-aware inter-area travel, in-area wandering, and a generic pursue/overlap/pickup-delay/act interaction loop. Two tasks, chosen by assigned area: resource collection (Resource Area) and the seed collect/plant task (Seed Area or Crop Area), a single two-phase job whose phase (collect vs plant) follows the slave's carry and current location.
- `scripts/gameplay/entity_movement.gd` - shared ease-in/cruise/ease-out movement helper used by every entity director that walks an actor toward a target; tuning lives on `GameState` so one knob retunes prey, bone slaves, and future entities together.
- Focused subsystem scripts handle larger features; do not grow `main.gd` when a feature has a clear owner.

Upgrade tree
- The upgrade tree lives under `scripts/upgrades/`: `upgrade_defs.gd` declares authored node/effect data, `upgrade_registry.gd` normalizes and exposes it, `upgrade_service.gd` validates costs/prereqs and applies ranks through `GameState`, and `upgrade_tree_view.gd` / `upgrade_tree_node_widget.gd` render the overlay.
- Visible nodes, connector lines, outlines, and faces relay ownership, prerequisite path state, affordability, and tracking with white/grey/red/green/purple styling

Core loop
- Seeds: the seed button alternates seed type and emits draggable seeds.
- Crops: seeds dropped on empty crop plots grow into crops with capacity; prey reserve and consume matching crop capacity.
- Prey: prey spawn from the left into the staging area, wander, feed from matching crops, become fattened, then exit right unless dragged to the creature.
- Creature: accepts only fattened prey. Feeding grants satiety until the current tier threshold is met; claiming growth applies the tier reward and grows the creature.
- Resources: feeding prey to the creature emits bones, viscera, and prey-specific drops into the Resource Area. Resources can be clicked, stored up to wallet caps, sold, or auto-sold.

Areas
- Creature Area: top-centered bounds for the visible creature.
- Resource Area: between Creature Area and crop field; creature drops land here.
- Crop Field: lower-middle plot grid.
- Staging Area: left lower play area where prey enter and wander.
- Exit Area: right lower play area where fattened prey leave and despawn.
- Seed Area: upper-left wedge left of the Creature Area, its top edge overlapped by the seed button, where bone slaves spawn and enter.

Passive object placement
Loose passive objects use shared/generic avoidance/landing rules where applicable: seeds, creature-dropped resources, and future passive drops.

Bone slaves / dormant minions
Bone slaves are the live worker system. Each slave has an assigned area (default Resource Area), which is the task lever; it enters via the Seed Area, then travels to its working area routing around the Creature Area (never through it) and wanders there. Resource-Area assignment runs loose-resource pickup. Seed-Area and Crop-Area assignment both run the one seed collect/plant task (entering either area is an entry point to the same job): a single two-phase job whose phase follows the slave's carry and current location — an empty carry collects loose seeds in the Seed Area (pressing the seed button to make more when none are available, capped by `bone_slave_seed_carry_capacity`); a full carry plants in the Crop Field (one seed per empty plot, matching crop type); a partial carry plants if it is in the Crop Field or collects if it is in the Seed Area. The working area follows the resolved phase (collecting -> Seed Area, planting -> Crop Field), so the slave loops collect -> travel -> plant -> travel; the assigned area stays fixed. A seed-task slave with no immediate work holds position instead of wandering (e.g. while just-pressed seeds settle), idle-wandering only while it waits for a crop plot to free up (full carry, in the Crop Field, no empty plot). Staging/Exit assignment only wanders. Minion rats are dormant with cap 0; retained minion code is legacy reference/compatibility only. Do not revive old fudge, container, or eat/transport jobs.

Removed legacy systems
Door, fudge production, containers, pathogen, chum, wild-rat behavior, trad-animal behavior, cheese crumbs, resource feeding, and auto-feed are removed from the live game. New work should not reference them except to safely delete or quarantine dormant legacy code.

---

UI elements
- Creature: visible prey drop target; hover shows satiety/reward tooltip.
- Growth reward bar: appears above creature when a satiety tier is ready to claim.
- Seed button: emits draggable seeds.
- Crop field: visible plot grid and crop capacity tooltips.
- Resources chart: amount, sell, and auto-sell only.
- Cash readout: total player money.
- Upgrades button: opens the upgrade tree overlay.
- Options button: opens the options overlay.
