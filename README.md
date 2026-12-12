# 3d-horror

A first-person horror game set on a spaceship that is coming apart. You are the
only suit on the deck. You work the shift, keep the hull whole, and build an
escape pod out of what the ship still has. Something else is on the deck with
you, and it lives in the walls.

Built with Godot 4.7 (Forward+), about thirty scripts and eight shaders.

## The experience

You start with a lamp, a job list and three minutes. The deck is old: paint
coming off the ribs, cargo clamps, a reactor that hums, a window with a black
hole on the far side of it. The ship turns slowly, so the stars move past the
glass even when you stand still.

Nothing in the ship strobes or screams. The fear comes from three things:

- **The light is a limited thing.** The lamp runs off a cell. Every stretch you
  walk lit is a stretch you cannot walk lit later, and the dark is where the
  ship lets things be seen.
- **The ship is never quite empty.** A vent opens two eyes as you pass. A shape
  stands at the side of your visor for one heartbeat. Something is out on the
  hull, on the far side of the glass.
- **The thing in the walls learns your shift.** The better you keep the hull,
  the more it comes out. A spotless run is not a safe run.

Sound does most of the rest. The ship breathes, metal knocks somewhere down the
spine, and your own boots are the loudest thing on the deck.

## How a shift works

A shift is three minutes of ship time.

1. The HUD gives you four jobs, one in each work room.
2. Walk to the wall locker in that room and press `E` to pull the material the
   job needs. A job takes three units.
3. Carry it to the work station in the same room and press `E`. The port
   swallows the parts and the job is done.
4. A finished job leaves two escape-pod parts and a tool in your hands. The tool
   stays with the suit for the rest of the run.
5. Load the pod parts at the **ESCAPE POD** in the dock. The pod is a blue
   hologram, and every part you load turns one section of it solid.

The pod needs **96 parts**. A clean shift is worth 8, so a perfect run is twelve
shifts.

When the shift ends, the hull loses 10 points for every job you left undone. At
zero hull the run is over.

The first shift holds your hand with a few hints that stay up until you have
really done the thing they ask. After that, the deck is yours.

## Controls

| Key | Action |
|---|---|
| `W` `A` `S` `D` | Walk |
| `Shift` | Run. The thing in the walls hears the boots |
| Mouse | Look |
| `F` | Suit lamp on and off |
| `E` | Use a locker, a work station, the pod, or a breach. Mash it to break a hold |
| `Esc` | Free the cursor |
| `R` | Start the run again, after the card comes up |

## The suit lamp

The lamp is a cell, not a switch. It holds about 160 seconds of light, and it
fills again only while it is off, at about the same rate. A lit hallway costs
light later.

The beam is weak on purpose. It picks out the deck a few metres ahead and leaves
the rest of the corridor to the room lamps. What it does not reach is where the
ship keeps its shapes. As the cell runs down the beam dims and stutters, so the
dark arrives before the light does.

With the lamp off, the ship is much more willing to let something be seen: the
shapes come sooner, more often, and taller.

## The hull

Hull integrity is the number that decides how bad the night gets. It starts at
100 and it only goes down. Jobs keep it; the thing takes it.

From the third shift, the hull can tear open somewhere on the deck. The rent
bleeds hull points every second it stays open. Stand at it with sealant and
press `E` to weld it shut. Sealant Foam is the right answer; Hull Plate or a
Bolt Pack will do in a pinch.

## The thing in the walls

Hull integrity sets how close it comes:

- **80 and above** it is only ever a jumpscare. Its eyes glare out of a vent, or
  its body pops into a corridor for a second and is gone. It never gets onto
  the deck and it is never seen coming out of the walls.
- **80 to 45** it shows itself: in a doorway or out in a hall. Look at it and
  it goes back. Walk up to it and it lashes out, and the hull pays for it.
- **45 to 25** it climbs the walls and hangs off the ceiling. Come near and it
  drops down and runs you down. It speeds up while the chase lasts, but never
  quite as fast as a sprint.
- **25 and below** it hunts.

It is a starved thing, not a stunt: a long narrow skull, dark wet skin, a mouth
of thin needles and two small eyes that catch the light. It breathes, its jaw
works, and its head tips down to keep its eyes on your visor. It never blinks
out of a room; it walks off and pulls itself back into a vent. If you come
close while it is on its way out, it turns round and runs at you instead.

If it gets hold of the suit, the view locks onto its face and you mash `E` to
break the hold. That costs one unit of whatever you are carrying most of. With
nothing left to spend, the hold is the end of the run.

Every shift adds pressure, so the same hull reads lower each night. The thing
gets bolder as the pod fills up, and the beats between scares get shorter.

## The quieter scares

Not everything that watches can hurt you. Some of it is only there to be seen:

- **Vents** open two eyes between the slats as you pass.
- **A shape in a hall**, sometimes where you are about to walk, sometimes far
  down a corridor, there long enough to be sure of.
- **A figure by a wall** at the edge of your visor: it is there for about a
  second and gone the moment you turn your head. It never crosses the room.
- **Something at the window**, standing on the far side of the glass against the
  stars, lit only by its own eyes. Sometimes it walks across the outside of the
  hull instead.

## Endings

The run ends in one of two ways, and both show a card until `R` is pressed.

**The pod seals.** The last shot is out in space, four kilometres from the ship.
There is nothing but stars. Then the suit turns its helmet, and the thing is
standing right behind it, already looking back. It leans in. The card comes up
on the far side of the blackout.

**The suit signal is lost.** The thing has you, and there is nothing left to
tear loose.

## The ship and the setting

Five rooms off a central spine: the cockpit, the bio plant, the dock, the
reactor and the spine itself. The deck turns slowly under the stars, and a black
hole is always out past the glass, its light bent over the top of the shadow.

Every room has its own voice: the cockpit is quiet and blue, the bio plant is
green under grow lamps, the dock is cargo clamps and a half-built pod, and the
reactor hums and glows from a pit you can fall into.

## Story

There is no cutscene. The ship tells you what happened through three nav logs in
the cockpit and writing on the bulkheads: department stencils, maintenance
reminders, and the last crew's warnings chalked over them. Every rule you learn
lands in the side panel and stays there.

The short version: the haulers towed a derelict in, and the derelict already had
a crew. The manifest lists one pod kit and ninety-six parts. Nobody loads a pod
onto a ship that still flies.

## Sound

The audio in `audio/` is generated placeholder sound, so the ship is not silent:
drones, metal groans, knocks, drips, radio static and a vent scurry. It is safe
to replace. See `audio/README.md` for the file list and what each emitter does.

There are no alarm or siren loops on purpose. Red light on this ship means the
thing is out, never that something is beeping.

## The project

- **Engine:** Godot 4.7.2, Forward+ renderer, Jolt physics.
- **Scene:** one main scene, `Godot_space.tscn`. The ship, the rooms, the props
  and the lights live in it.
- **Scripts:** about thirty GDScript files. Separately: the suit (`player.gd`,
  `flashlight.gd`, `view_shake.gd`), the shift (`day_manager.gd`, `task_point.gd`,
  `resource_locker.gd`, `escape_pod.gd`, `hull_breach.gd`), the monster
  (`monster_director.gd`, `monster_creature.gd`, `vent.gd`), the scares
  (`passing_shadows.gd`, `window_scares.gd`), the ending (`space_ending.gd`) and
  the world (`ship_rotation.gd`, `black_hole.gd`, `starfield.gd`, `space_bodies.gd`).
- **Shaders:** seven, for the hull plating, hazard stripes, the planet, the sky,
  the black hole disc, star glow and the vignette.
- **Props:** most of the small furniture — lockers, work stations, the pod, the
  breach, the vents — is built in code from simple meshes, so a unit can be
  retuned with exports instead of editing a model. Only the ship and the monster
  are hand-placed in a scene file.
- **Art:** the monster is a scene of primitives, placed node by node, so it can
  be reshaped in the editor. All of the art is built this way; the project has no
  imported models.
- **Tuning:** the numbers that shape the run are exported on the nodes that use
  them — light seconds, hull thresholds, beat gaps, chase speed, lunge distance.
  Open a node in the inspector to change the night.

### Layout

```
project.godot          engine settings
Godot_space.tscn       the whole ship
*.gd                   one script per system or prop
*.gdshader             hull, shadows, sky, black hole
audio/                 placeholder sound
.github/workflows/     the browser build
```

## Play in the browser

The game is exported to WebAssembly and published to GitHub Pages on every push
to `main`:

**https://isaiah-coder11.github.io/3d-horror/**

Click the page first so it takes the keyboard. The first load pulls the engine
down as a large WebAssembly file, so give it a few seconds.

One-time setup: in the repository, Settings → Pages → Build and deployment →
Source: **GitHub Actions**. The workflow in `.github/workflows/pages.yml` does
the rest on the next push: it fetches Godot 4.7.2 and the export templates,
imports the project, exports to `build/`, checks that `index.html`, `index.wasm`
and `index.pck` are all there, and publishes the folder.

The build is single-threaded on purpose: a threaded Godot build needs
`COOP`/`COEP` headers, and GitHub Pages cannot send them. It needs no other
configuration and no server code.

## Play it on the desktop

Open `project.godot` in Godot 4.7 and press F5.

## Run it locally in a browser

1. Install the Godot 4.7.2 export templates (Editor → Manage Export Templates).
2. Project → Export → **Web** → Export Project, and save into `build/index.html`
   (`build/` is ignored by git).
3. Serve that folder over HTTP — opening the file directly will not work:

   ```bash
   python3 -m http.server 8000 --directory build
   ```

4. Open <http://localhost:8000>.
