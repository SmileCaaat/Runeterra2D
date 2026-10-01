# Ryze archived VFX delivery

The five finalized Ryze visual previews from `hero-archive` are stored in this project as standalone Godot scenes:

- Basic attack: `res://scenes/vfx/ryze_replicas/basic_attack_preview.tscn`
- Q: `res://scenes/vfx/ryze_replicas/q_preview.tscn`
- W: `res://scenes/vfx/ryze_replicas/w_preview.tscn`
- E: `res://scenes/vfx/ryze_replicas/e_preview.tscn`
- R: `res://scenes/vfx/ryze_replicas/r_preview.tscn`

Open and run a scene to preview it. Press **Space** to play; for R, press **Space** during the channel to interrupt. The package includes the preview scripts, emitter runtime, shaders, derived PNG textures, and exported mesh JSON required by these scenes.

The same five scenes are now wired to live Ryze actions. Basic attack and Q use the archived orb/trail/impact scenes; W uses the archived cage; E uses the archived flight, hit, and timed mark for each real bounce. These replace the previous BA/Q/W/E sprites and impact visuals. R keeps its current winddown and landing effects, with the archived Start_Ally and End_Ally sequence layered over its live channel.

The controller remains authoritative for collision, target selection, damage, root duration, E bounce selection, and R teleport timing. Preview cameras, floor meshes, lighting, and environment nodes are removed when these scenes spawn in combat. R's visual channel duration is set from the same CombatDatabase rule as the live cast.

Standalone preview remains available by opening and running any scene above. Press **Space** to play; for R, press **Space** during the channel to interrupt.

The copied textures and mesh JSON are derived preview assets. No League `.bin`, `.tex`, or `.scb` source files are included.
