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
| `radio_static.wav` | cryo pod hatch (`CryoPod`) | one-shot hiss when the hatch releases |
| `metal_knock.wav` | corridor | one-shot every 5–15 s |
| `clang.wav` | player (`SuitAudio`) | one-shot, never sooner than every 2 minutes |
| `footsteps.wav` | player (`SuitAudio`) | one-shot every 15 minutes |
| `footsteps.wav` | monster director, copied sprint (`EchoSteps`) | one-shot a moment after the suit starts to run, from a few metres behind it, lower pitch |
| `scurry.wav` | player (`SuitAudio`) | one-shot every 35–90 s |
| `breathing.wav` | corridor, quiet | loops |
| `breathing.wav` | cabin 2, under the bed (slow, low) | loops |
| `ambience_spine.wav` | cabin 1 (slow, low) | loops |
| `scurry.wav` | cabin 3, inside the walls | one-shot every 18–46 s |
| `crew_log.wav` | cockpit log player | one-shot every 14–26 s |
| `cabin_screech.wav` | monster director, cabin jumpscare | one-shot, once per run |
| `bird_whistle.wav` | `BirdCalls` node, random spot around the suit | soft, low one-shot every 45–110 s (first after 25 s), random pitch |
| `bird_whistle_warped.wav` | monster director, the calling | badly broken copy: plunging pitch, growl, crushed and torn one-shot on the same frame as each monster jumpscare (pop or peek, cabin jumpscare, pod jumpscare, finale lunge). It never plays for the vent eyes alone |

The `SuitAudio` node under the player carries the four sounds that should be heard
wherever you are on the ship (scurry, clang, radio static, footsteps): they are
played at head height on the suit itself, so distance never reduces them — the
muffling is baked into the samples instead.

Loops are set automatically by `ambience.gd` (both Ogg and WAV). Intermittent
emitters start silent and fire on a random gap; the gap range is the `min_gap` /
`max_gap` value on each node. The random bird whistle is the exception: it is
spawned by `bird_whistle.gd` (`BirdCalls` node) at a random spot a few metres
from the suit, so it is heard before it is placed.

The warped bird call is the calling. `_play_calling()` in `monster_director.gd`
plays it where the thing lands, on the same frame the jumpscare starts. It only
plays when a monster body really comes out: the eyes in a vent stay silent. A
jumpscare never waits for the fog first: the fog lead only runs on the beats
where the thing will stand and walk.

Now and then the whole ship falls completely silent. The `Silence` autoload
(`silence.gd`) mutes the Master bus for a random length, then brings the sound
back. The wait between silences and the length of each silence are both picked
fresh in the exported ranges `min_wait` / `max_wait` (18–50 s) and `min_length`
/ `max_length` (2.5–9 s). Nothing is heard during a silence. The game never
starts a silence while the cryo wake screen is open. It also never starts a silence
once the escape pod is finished, so every sound cue of the final pod choice
stays audible. A silence that is already running ends at once when the pod is
finished.

Every emitter also varies itself on each repeat, under the node's **Variation**
group: `vary_pitch` (0.04 = ±4% pitch), `vary_db` (±1.2 dB) and `vary_position`
(±0.35 m for room emitters; the suit sounds stay on the player). Set any of them
to 0 to make that emitter repeat identically every time. The `pitch` export
re-pitches a sample for good: the cabin sounds run below 1.0 so they sit lower
than the same sample in the spine.
