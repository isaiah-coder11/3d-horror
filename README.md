# 3d-horror

A first-person horror game set on a spaceship that is coming apart. You are a
salvage hand on the hauler Bezaleel, woken early from your cryo pod in the
middle of a contract to strip a derelict. The crew is gone, the deck is dark,
and the escape pod still has to be built. You work the shift, keep the hull
whole, and build the escape pod out of what the ship still has. Something else
is on the deck with you, and it lives in the walls.

Built with Godot 4.7 (Forward+), about forty scripts and nine shaders.

## The experience

You wake up in the cryo pod, climb out into the spine with a lamp, a job list
and a long first shift of four and a half minutes. The deck is old: paint
coming off the ribs, cargo clamps, a reactor that hums, a window with a black
hole on the far side of it. The ship turns slowly, so the stars move past the
glass even when you stand still.

The ship almost never screams: one cabin in each run keeps a single scream for
the moment the suit walks out of it. The fear comes from three things:

- **The light is a limited thing.** The lamp runs off a cell, and only a
  Battery Pack fills that cell again. Every stretch you walk lit is a stretch
  you cannot walk lit later, and the dark is where the ship lets things be
  seen.
- **The ship is never quite empty.** A vent opens two eyes as you pass. A shape
  stands at the side of your visor for one heartbeat. Something is out on the
  hull, on the far side of the glass.
- **The thing in the walls learns your shift.** The better you keep the hull,
  the more it comes out. A spotless run is not a safe run.

Sound does most of the rest. The ship breathes, metal knocks somewhere down the
spine, and your own boots are the loudest thing on the deck.

## How a shift works

A shift is three minutes of ship time. The first shift is longer: it lasts four
and a half minutes, because it carries the opening and the rules hints.

Each job in the list names the room to walk to (`JOB IN COCKPIT`). The work
station in that room has a marker that floats over it and faces the suit, so it
is found by sight even in the dark. The marker gives the room, the job, and the
material the job needs, with a live count of how many the suit is carrying:
`NEEDS  3 x Hull Plate  (you have 1)`.

1. The HUD gives you four jobs, one in each work room.
2. Walk to the wall locker in that room and press `E` to pull the material the
   job needs. A job takes three units.
3. Carry it to the work station in the same room and press `E`. The port
   swallows the parts and the job is done.
4. A finished job leaves three escape-pod parts and a tool in your hands. The tool
   stays with the suit for the rest of the run.
5. Clearing all four jobs in one shift adds one **Pod Pack** to your kit. It is
   worth 12 parts at the pod.
6. Load them at the **ESCAPE POD** in the dock. The pod is a blue hologram, and
   every part you load turns one section of it solid.

The pod needs **96 parts**. There are two ways to fill it, and the suit chooses:

- **Do the jobs.** Each job gives 3 pod parts, and all four in a shift give one
  Pod Pack worth 12. A clean shift is worth 24, so a perfect run is four shifts.
- **Feed it the ship's stock.** Pressing `E` at the pod loads everything the suit
  carries: pod parts, Pod Packs, and any materials pulled from the lockers (1
  part per unit). Scavenging every locker in a shift fills the pod in about six
  shifts. The two ways can be mixed freely.

When the last part goes in, the shift clock stops and the last choice begins.
Press `E` at the pod to climb in, or stay out and get behind the pod. You have
a few seconds to decide. Walking away from the pod, or stepping behind it,
starts the thing coming for it.

When the shift ends, the hull loses 10 points if any job is left undone. At
zero hull the run is over.

The lockers refill every shift, but with less each time. The job lockers always
hold exactly the three units their job spends. The spare stock in the other
lockers runs: six units on shifts 1 and 2, five on 3 and 4, three on 5 and 6,
one on 7 and 8, and from shift 9 nothing past the job stock. Spare stock is
either spent on a hull breach or fed straight into the pod. Late in a run a
hull breach has to be paid for with a job's own parts, and the lamp has nothing
to run on but the cell it already holds.

Now and then a ship fault opens somewhere on the deck: a wall panel starts
flashing amber, a banner names it, and the HUD counts it down. Walk to it and
press `E` once for each pull its lever needs. Fixed in time, it pays 2 pod
parts. Left until it runs out, the hull pays the penalty, and a breaker trip
also kills that room's lamps for the rest of the shift.

The run opens in a cryo pod. The suit wakes in berth 06 off the spine with the
lid shut: a short backstory shows over the closed hatch, and a click or `SPACE`
releases it. The deck is held still until the hatch is open. The wake screen is
also where the language is chosen — English or Spanish — and every line on the
deck follows that choice. There is no rules panel any more: the rules are
learned by playing. The hint bar under the HUD brings each line up when the
deck shows it, and each line stays until the suit has done the thing it asks:
moving and noise, the lamp and its cell, a wall locker, a work station, loading
the pod, the thrown bolt, what an undone job costs at nightfall, the hull tiers
and the grab, faults, what a Battery Pack and the shrinking stock mean, and the
rule of the finished pod (hide behind it, do not climb in). Each rule line stays
up for nine seconds. A rule never waits on an earlier one: whichever rule the
deck has shown comes up next, and a skipped rule still comes up when its own
fact lands. After that, the deck is yours.

## Controls

| Key | Action |
|---|---|
| `W` `A` `S` `D` | Walk |
| `Shift` | Run. The thing in the walls hears the boots |
| Mouse | Look |
| `F` | Suit lamp on and off |
| `B` | Fit a Battery Pack and fill the suit lamp |
| `Q` | Throw a Bolt Pack: the clang pulls the thing over to look at it |
| `E` | Use a locker, a work station, the pod, a breach or a fault. Mash it to break a hold |
| `Esc` | Free the cursor |
| `R` | Start the run again, after the card comes up |

## The suit lamp

The lamp is a cell, not a switch. It holds about 160 seconds of light, and it
does not recharge on its own. The only thing that fills it again is a Battery
Pack: press `B` with a pack in your kit and the cell goes back to full and the
beam comes on.

A Battery Pack is also on the breach's list of sealants. Every pack fitted to
the lamp is one the hull does not get.

The lamp is not topped up between shifts. The cell carries over whatever the
last shift left in it.

The beam is weak on purpose. It picks out the deck a few metres ahead and leaves
the rest of the corridor to the room lamps. What it does not reach is where the
ship keeps its shapes. As the cell runs down the beam dims and stutters hard, so
the dark arrives before the light does. When the cell is flat the bulb keeps a
faint, fast-flickering ember: enough to see the deck close to the suit, never
enough to light a room.

With the lamp off, the room lamps and a low fill of ambient light keep the deck
dimly visible, never pitch black. The ship is also much more willing to let
something be seen: the shapes come sooner, more often, and taller.

The deck carries wet patches that catch the lamps, and fine dust hangs in the
air around the suit, so every beam has depth in it. The view runs through a worn
visor: the rim bends the room by a hair and splits the colour there, grime sits
on the inside of the glass, each slow breath fogs the lower corners, and now and
then one band of the picture tears sideways for a blink while the colour drains.
While the thing is out on the deck the breath quickens, the mist thickens and
the colour fringe widens, then eases back when the deck is quiet again. The HUD
sits above this finish and stays clean.

When the thing is out on the deck, the ship itself can change with it. Each
time it shows up, a few of these are rolled at random, and each one may not
happen at all: a room's lamps wash red, another room's lamps cut out to a bare
glow, the ambient light drops and turns a dim red-brown, the stars outside
fade almost to black, or the dust in the air turns red and swells. The change
fades in over half a second, holds while the thing is out, and eases back once
the deck is quiet again.

## The hull

Hull integrity is the number that decides how bad the night gets. It starts at
100 and it only goes down. Jobs keep it; the thing takes it.

From the third shift, the hull can tear open somewhere on the deck. The rent
bleeds hull points every second it stays open. Stand at it with sealant and
press `E` to weld it shut. Sealant Foam is the right answer; Hull Plate, a
Bolt Pack or a Battery Pack will do in a pinch. A breach is named by its own
alert banner at the start of the shift. Alerts never overwrite each other: an
alert that lands while another is on screen waits its turn and gets its own full
time.

## The thing in the walls

Hull integrity sets how close it comes:

- **80 and above** it is only ever a jumpscare. Its eyes glare out of a vent, or
  its body pops into a corridor for a second and is gone. It never gets onto
  the deck and it is never seen coming out of the walls.
- **80 to 45** it shows itself: in a doorway or out in a hall. Look at it and
  it goes back. Walk up to it and it lashes out, and the hull pays for it.
- **45 to 25** it climbs the walls and hangs off the ceiling. Come near and it
  drops down and runs you down. It speeds up while the chase lasts, but never
  quite as fast as a sprint. Some showings start on the wall of a vent: it
  plasters itself flat to the plate beside the slats, crawls along the metal,
  then throws itself at you. If you have run far enough by the time it lands,
  it misses, crouches on the deck, and is gone; if you are still close it takes
  hold of the suit. Other showings start on the ceiling: it creeps along the
  ceiling over the suit, lets go, drops to the deck and starts the chase.
  From the hunt tier on, some hunts open the same way, off the ceiling.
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
gets bolder as the pod fills up, and the beats between scares get shorter. On a
clean eight-shift run it stays in the walls for the first two nights, shows
itself from the third, chases in the sixth, and hunts outright on the last
night.

Every shift ends with a score: 100 for each job done, plus the hull left, plus
how far the pod has come. The best score of the session stays on the banner, so
there is a number to beat on the next shift.

**It stalks.** Once the hull is down to the close stretch it also comes onto
the deck between showings and walks it slowly, looking for the suit. A walking
suit is quiet enough to slip past it. A sprint is heard down the spine: it
turns and comes after the suit at a run. Walking right up to it does the same.
A thrown Bolt Pack lands with a clang and pulls it over to look at the spot for
a few seconds, so the suit can walk away while it does. Press `Q` with a Bolt
Pack in the kit to throw one.

**It uses the rules.** Two of its scares are built on the ship's own rules. In
the close stretch the thing in the walls pulls a room's breaker: walk into a
room and its deck lamps can die for a few seconds, so the suit lamp and its
cell are all that is left. And a sprint is copied: a moment after the suit
starts to run, the same boots sound again a few metres behind it. Nothing is
in the room for either scare. The steps are only steps.

**Standing still.** Stand in one place for about fifteen seconds and the thing
comes for the suit in the open, in pieces.
It appears far down the corridor, runs at the suit for a second, then is gone.
Two seconds later it is back, a little closer, and runs again. It keeps coming
back a little closer each time, so the gap closes over several showings, until
it is right in front of the suit. Then the end is quick: the face fills the
visor, eyes and teeth, the suit locks up, the teeth swell, the mouth opens
wide, and it snaps shut in one bite. That is the end of the run. One step
before the grab breaks the count and it is gone.

## The quieter scares

Not everything that watches can hurt you. Some of it is only there to be seen.
Only one body of the thing is ever on screen at a time: a window visit or a
passing figure holds the director's own showings back until it is gone.

- **Vents** open two eyes between the slats as you pass.
- **A shape in a hall**, sometimes where you are about to walk, sometimes far
  down a corridor, there long enough to be sure of.
- **A figure by a wall** at the edge of your visor: it is there for about a
  second and gone the moment you turn your head. It never crosses the room.
- **Something at the window**, standing on the far side of the glass against the
  stars, lit only by its own eyes. Sometimes it walks across the outside of the
  hull instead.
- **One cabin is different.** Each run picks one of the three crew cabins at
  random. The first time the suit steps out of that cabin, the thing is already
  in the corridor in front of the visor: mouth wide, one scream, and the suit
  cannot look away for a breath. Then it is gone. It cannot hurt you, and it
  never happens again in that run.

## Endings

There is one way to win, and every ending shows a card until `R` is pressed.

**You climb into the pod.** If the suit presses `E` at the finished pod, the
thing is already inside it. It comes out at your visor, wide mouthed, and the
suit signal is lost.

**You hide behind the pod (win).** If the suit stays out of the pod and stands
in the pocket of deck behind it, the thing walks in from the dock door and
never sees you. It climbs into the pod instead, and the pod leaves the ship with
the thing aboard. The suit is still on the deck. Card: *IT LEFT IN THE POD*.

**You stay anywhere else.** If the suit is not behind the pod when the thing
reaches the hatch, it comes for you and eats you. Card: *SUIT SIGNAL LOST*.

Every end where the thing eats the suit uses the same last bite: its teeth
swell, its mouth opens wide across the visor, and then it snaps shut.

**The suit signal is lost.** The thing has you, and there is nothing left to
tear loose.

## The ship and the setting

Five rooms off a central spine: the cockpit, the bio plant, the dock, the
reactor and the spine itself. Three crew cabins open off the spine too, behind
narrow hatches: beds dragged half off their frames, chairs on the floor, desks
buried under loose pages, and one readable note on each desk. Each cabin carries
its own trace of the crew: six plates set out on the deck in Cabin 1 for five
people, a dark shape under the bed in Cabin 2 that breathes, and slow movement
inside the walls of Cabin 3. The bulkheads of the cabins carry writing too. On
the spine, a dragged blood streak runs from Cabin 1's hatch down the deck to the
reactor hatch, with two handprints on the wall beside that hatch. The side
strips of the spine hold what the crew left behind: stacked crates and a tipped
trolley under the window, a gas cylinder rack with one cylinder on the floor, a
suit slumped against the wall between the two cabins with its chest lamp still
lit, the crew's footlockers, and plates and pages spilled from Cabin 1's hatch.
Holding a note
open makes the cabin lamp overhead sink and stutter. The deck turns slowly under
the stars, and a black hole is always out past the glass, its light bent over
the top of the shadow.

Every ceiling lamp sits in a dark framed fitting with a warm frosted diffuser
and cross ribs, not one bare white panel (`lamp_fixtures.gd`). Hull plates
vary from plate to plate: some are cut in another tone, a few are replacement
plates in a different paint, and grime clouds and scuffs cross the seams. A very
faint fill light rides the visor, and the visor vignette only dims the screen
edges instead of blacking them out, so geometry stays readable in the dark.

Every room has its own voice: the cockpit is quiet and blue, the bio plant is
green under grow lamps, the dock is cargo clamps and a half-built pod, and the
reactor hums and glows from a pit you can fall into.

## Story

There is no cutscene. The ship tells you what happened through the nav logs in
the cockpit, the notes left on the desks in the crew cabins, and writing on the
bulkheads: department stencils, maintenance reminders, and the last crew's
warnings chalked over them. Every rule you learn lands in the side panel and
stays there.

The short version: the haulers towed a derelict in, and the derelict already had
a crew. The manifest lists one pod kit and ninety-six parts. Nobody loads a pod
onto a ship that still flies.

## Sound

The audio in `audio/` is generated placeholder sound, so the ship is not silent:
drones, metal groans, knocks, drips, radio static, a vent scurry and, now and
then, a bird whistle. Each cabin
has a quiet emitter of its own, pitched down low. It is safe to replace. See
`audio/README.md` for the file list and what each emitter does.

Now and then a soft, quiet bird whistle sounds somewhere off in the ship, a few
metres from the suit and always from a new spot (`bird_whistle.gd`). The gaps
between calls are long (45–110 s). It is the only living sound on the ship. The
same whistle comes back badly warped and distorted the moment the thing jumps
out at you: that broken call is the calling. It plays on the same frame as the
scare (a pop or a peek, the cabin jumpscare, the pod jumpscare, the finale
lunge), so the jumpscare has no fog wait in front of it. The distorted call
never plays without the monster: the vent eyes on their own are silent. The
clean whistle is harmless; the broken one means it is already there.

Now and then the whole ship falls completely silent. A silence comes at a random
moment and lasts a random length (2.5–9 s), then the sound comes back. No
silence comes during the final escape pod choice, so the pod's sound cues always
stay audible. See `silence.gd`.

There are no alarm or siren loops on purpose. Red light on this ship means the
thing is out, never that something is beeping.

## The project

- **Engine:** Godot 4.7.2, Forward+ renderer, Jolt physics.
- **Scene:** one main scene, `Godot_space.tscn`. The ship, the rooms, the props
  and the lights live in it.
- **Scripts:** about forty GDScript files. Separately: the suit (`player.gd`,
  `flashlight.gd`, `view_shake.gd`), the shift (`day_manager.gd`, `task_point.gd`,
  `resource_locker.gd`, `escape_pod.gd`, `hull_breach.gd`, `ship_fault.gd`), the
  monster (`monster_director.gd`, `monster_creature.gd`, `vent.gd`), the scares
  (`passing_shadows.gd`, `window_scares.gd`, `presence_sights.gd`) and the world
  (`ship_rotation.gd`, `black_hole.gd`, `starfield.gd`, `space_bodies.gd`,
  `lamp_fixtures.gd`).
- **Shaders:** nine, for the hull plating, hazard stripes, the planet, the sky,
  the black hole disc, star glow, the shadow figure and the old-screen finish
  (`old_screen.gdshader`: warm faded colour, film grain, soft scanlines, the
  vignette, visor lens curve and colour fringe, grime, breath mist and the rare
  false-step tear).
- **Props:** most of the small furniture — lockers, work stations, the pod, the
  breach, the fault panels, the vents — is built in code from simple meshes, so a unit can be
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
