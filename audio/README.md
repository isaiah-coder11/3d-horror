# Ship audio slots

The files in this folder are generated placeholders — hums, groans, knocks, drips,
a two-tone siren and a vent scurry — so the ship is not silent. They are safe to
replace: drop a `.ogg` or `.wav` in with the same name and the emitter picks it up
on the next run. To use a different name, point the `path` export on that node at it.

| File | Where | Behaviour |
|---|---|---|
| `ambience_spine.wav` | corridor | loops |
| `hull_groan.wav` | corridor | one-shot every 9–22 s |
| `metal_knock.wav` | corridor | one-shot every 5–15 s |
| `breathing.wav` | corridor, quiet | loops |
| `ambience_cockpit.wav` | cockpit | loops |
| `crew_log.wav` | cockpit log player | one-shot every 14–26 s |
| `ambience_bio.wav` | bio plant | loops |
| `drips.wav` | bio plant | one-shot every 3–9 s |
| `ambience_dock.wav` | dock | loops |
| `siren.wav` | dock + reactor strobes | loops |
| `ambience_reactor.wav` | reactor | loops |
| `reactor_hum.wav` | reactor | loops |
| `scurry.wav` | corridor vent, bio, dock, reactor | one-shot every 12–38 s, quiet and distant |

Loops are set automatically by `ambience.gd` (both Ogg and WAV). Intermittent emitters
start silent and fire on a random gap; the gap range is the `min_gap` / `max_gap`
value on each node.
