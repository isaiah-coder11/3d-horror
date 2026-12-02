# Ship audio slots

The files in this folder are generated placeholders — low beating drones, metal
groans, knocks, drips, radio static and a vent scurry — so the ship is not silent.
They are safe to replace: drop a `.ogg` or `.wav` in with the same name and the
emitter picks it up on the next run. To use a different name, point the `path`
export on that node at it.

There are deliberately no alarm or siren loops; the strobes are light only.

| File | Where | Behaviour |
|---|---|---|
| `ambience_spine.wav` | corridor | loops |
| `ambience_cockpit.wav` | cockpit | loops |
| `ambience_bio.wav` | bio plant | loops |
| `ambience_dock.wav` | dock | loops |
| `ambience_reactor.wav` | reactor | loops |
| `reactor_hum.wav` | reactor | loops |
| `radio_static.wav` | player (`SuitAudio`) | loops, quiet background |
| `metal_knock.wav` | corridor | one-shot every 5–15 s |
| `clang.wav` | player (`SuitAudio`) | one-shot, never sooner than every 2 minutes |
| `footsteps.wav` | player (`SuitAudio`) | one-shot every 15 minutes |
| `scurry.wav` | player (`SuitAudio`) | one-shot every 35–90 s |
| `breathing.wav` | corridor, quiet | loops |
| `crew_log.wav` | cockpit log player | one-shot every 14–26 s |

The `SuitAudio` node under the player carries the four sounds that should be heard
wherever you are on the ship (scurry, clang, radio static, footsteps): they are
played at head height on the suit itself, so distance never reduces them — the
muffling is baked into the samples instead.

Loops are set automatically by `ambience.gd` (both Ogg and WAV). Intermittent
emitters start silent and fire on a random gap; the gap range is the `min_gap` /
`max_gap` value on each node.

Every emitter also varies itself on each repeat, under the node's **Variation**
group: `vary_pitch` (0.04 = ±4% pitch), `vary_db` (±1.2 dB) and `vary_position`
(±0.35 m for room emitters; the suit sounds stay on the player). Set any of them
to 0 to make that emitter repeat identically every time.
