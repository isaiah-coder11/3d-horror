# Ship audio slots

Drop `.ogg` files here with these exact names and the emitters in `Godot_space.tscn`
pick them up on the next run (they are silent until then).

| File | Where | Behaviour |
|---|---|---|
| `ambience_spine.ogg` | corridor | loops |
| `hull_groan.ogg` | corridor | one-shot every 9–22 s |
| `metal_knock.ogg` | corridor | one-shot every 5–15 s |
| `breathing.ogg` | corridor, quiet | loops |
| `ambience_cockpit.ogg` | cockpit | loops |
| `crew_log.ogg` | cockpit log player | one-shot every 14–26 s |
| `ambience_bio.ogg` | bio plant | loops |
| `drips.ogg` | bio plant | one-shot every 3–9 s |
| `ambience_dock.ogg` | dock | loops |
| `siren.ogg` | dock + reactor strobes | loops |
| `ambience_reactor.ogg` | reactor | loops |
| `reactor_hum.ogg` | reactor | loops |
| `scurry.ogg` | corridor vent, bio, dock, reactor | one-shot every 12–38 s, quiet and distant |

Loops are set automatically by `ambience.gd`. Intermittent emitters start silent and
fire on a random gap; the gap range is the `min_gap` / `max_gap` value on each node.
