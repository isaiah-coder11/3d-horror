extends RefCounted
## Spanish for everything the suit reads on screen: the HUD, the prompts, the
## room and material names, and the shift manual. The key is the English line,
## exactly as it stands in the code, placeholders included.

const TEXT := {
	# ---------------------------------------------------------------- HUD
	"DEAD SHIFT": "DEAD SHIFT",
	"HULL INTEGRITY": "INTEGRIDAD DEL CASCO",
	"TASKS": "TAREAS",
	"INVENTORY": "INVENTARIO",
	"RULES": "REGLAS",
	"DAY %d     %s     TASKS %d/%d     POD %d/%d     PARTS %d": "DÍA %d     %s     TAREAS %d/%d     CÁPSULA %d/%d     PIEZAS %d",
	"     CRITICAL": "     CRÍTICO",
	"no jobs posted": "no hay trabajos",
	"empty handed": "manos vacías",
	"JOB IN %s": "TRABAJO EN %s",
	"         %d x %s   (have %d)": "         %d x %s   (tienes %d)",
	"         stowed in %s": "         guardado en %s",
	"         +%d pod parts": "         +%d piezas de la cápsula",
	"all %d jobs done: +1 x Pod Pack": "los %d trabajos hechos: +1 x Pack de cápsula",
	"all %d jobs: +1 x Pod Pack": "los %d trabajos: +1 x Pack de cápsula",
	"ALL JOBS DONE   —   1 x POD PACK added to your kit": "TODOS LOS TRABAJOS HECHOS   —   1 x PACK DE CÁPSULA añadido al equipo",
	"-  %d x %s": "-  %d x %s",

	# ------------------------------------------------------- suit systems
	"LAMP %d%%": "LÁMPARA %d%%",
	"LAMP OFF  (%d%%)": "LÁMPARA APAGADA  (%d%%)",
	"BATTERY PACKS %d": "BATERÍAS %d",
	"BATTERY PACKS %d   ·   [B] FIT ONE": "BATERÍAS %d   ·   [B] PONER UNA",
	"BOLT PACKS %d   ·   [Q] THROW ONE": "PACKS DE PERNOS %d   ·   [Q] LANZAR UNO",
	"NOISE %s": "RUIDO %s",
	"QUIET": "SILENCIO",
	"FOOTSTEPS": "PASOS",
	"HEAVY": "PESADO",
	"RUNNING": "CORRIENDO",
	"HULL BREACH": "ROTURA DEL CASCO",
	"FAULT %s  %s  %ds": "FALLO %s  %s  %ds",
	"%s LIGHTS OUT": "%s SIN LUCES",

	# ------------------------------------------------------------ banners
	"NIGHT %d  —  %d/%d tasks done.  Hull integrity -%d  (now %d)":
		"NOCHE %d  —  %d/%d tareas hechas.  Integridad del casco -%d  (ahora %d)",
	"NIGHT %d  —  all %d tasks done.  Hull integrity holds at %d":
		"NOCHE %d  —  las %d tareas hechas.  El casco se mantiene en %d",
	"%s LAMPS FAILED": "LUCES FUNDIDAS EN %s",
	"HULL BREACH IN %s": "ROTURA DEL CASCO EN %s",
	"   —   the suit lamp is all that is left": "   —   solo queda la lámpara del traje",
	"RULE LEARNED   —   %s": "REGLA APRENDIDA   —   %s",
	"FAULT   —   %s in %s   —   repair it in %d s": "FALLO   —   %s en %s   —   repáralo en %d s",
	"FAULT CLEARED   —   %s in %s   —   +%d pod parts": "FALLO RESUELTO   —   %s en %s   —   +%d piezas de cápsula",
	"FAULT IGNORED   —   %s in %s   —   hull -%d": "FALLO IGNORADO   —   %s en %s   —   casco -%d",
	"SHIFT SCORE %d   —   BEST %d": "PUNTOS DEL TURNO %d   —   MEJOR %d",
	"NEW BEST SHIFT   —   SCORE %d": "MEJOR TURNO NUEVO   —   PUNTOS %d",

	# ------------------------------------------------------------ tutorial
	"W A S D  to walk   ·   mouse to look   ·   SHIFT to run\nRunning is loud: the thing in the walls hears your boots and comes sooner. Walk to stay quiet.":
		"W A S D  para caminar   ·   ratón  para mirar   ·   SHIFT  para correr\nCorrer hace ruido: lo que vive en las paredes oye tus botas y viene antes. Camina para estar en silencio.",
	"F turns the suit lamp on and off. The cell drains while it burns and only a Battery Pack fills it — press B to fit one":
		"F  enciende y apaga la lámpara del traje. La célula se gasta mientras alumbra y solo una Batería la llena — pulsa B para poner una",
	"Press  E  at a wall locker to take its material. Materials go to the job that needs them, or straight into the pod":
		"Pulsa  E  en un armario de pared para coger su material. El material sirve para el trabajo que lo pide o va directo a la cápsula",
	"Press  E  at the work station in this room to hand in the material it lists. Each finished job makes 3 pod parts":
		"Pulsa  E  en el puesto de trabajo de esta sala para entregar el material que pide. Cada trabajo terminado da 3 piezas de cápsula",
	"All 4 jobs in a shift make 1 Pod Pack. Load parts and packs at the ESCAPE POD in the DOCK with E":
		"Los 4 trabajos de un turno dan 1 Pack de cápsula. Carga las piezas y los packs con E en la CÁPSULA DE ESCAPE, en el MUELLE",
	"Each job left undone costs 10 hull at nightfall. At 0 hull the run is over.":
		"Cada trabajo sin hacer cuesta 10 de casco al caer la noche. Con 0 de casco, la partida termina.",
	"Press  Q  to throw a Bolt Pack. The clang pulls the thing over to look at it, so walk away while it does":
		"Pulsa  Q  para lanzar un Pack de Pernos. El estruendo atrae a la cosa para que mire, así que aléjate mientras lo hace",
	"When the pod is full the thing comes for it: stay out and hide behind the pod. Climb in and it is already there.":
		"Cuando la cápsula esté llena, la cosa vendrá a por ella: quédate fuera y escóndete detrás de la cápsula. Si entras, ya está ahí.",

	# --------------------------------------------------------------- rooms
	"SPINE": "ESPINA",
	"BIO PLANT": "PLANTA BIO",
	"DOCK": "MUELLE",
	"REACTOR": "REACTOR",
	"COCKPIT": "CABINA",
	"NAVIGATION": "NAVEGACIÓN",
	"CABIN 1": "CAMAROTE 1",
	"CABIN 2": "CAMAROTE 2",
	"CABIN 3": "CAMAROTE 3",

	# ----------------------------------------------------------- materials
	"Hull Plate": "Plancha de casco",
	"Sealant Foam": "Espuma sellante",
	"Wire Spool": "Bobina de cable",
	"Bolt Pack": "Paquete de pernos",
	"Coolant Cell": "Célula refrigerante",
	"Thruster Coil": "Bobina de propulsor",
	"Circuit Board": "Placa de circuito",
	"Panel Latch": "Pestillo de panel",
	"O2 Canister": "Bombona de O2",
	"Battery Pack": "Batería",
	"Pod Pack": "Pack de cápsula",
	"Suit Lamp": "Lámpara del traje",

	# ------------------------------------------------------------- lockers
	"[E]  Open locker — %s  (%d left)      %s": "[E]  Abrir armario — %s  (quedan %d)      %s",
	"%s  x%d": "%s  x%d",
	"%s — empty": "%s — vacío",

	# --------------------------------------------------------- work stations
	"File the flight log": "Archivar el registro de vuelo",
	"Reseed the grow trays": "Sembrar las bandejas",
	"Restart the coolant loop": "Reiniciar el circuito refrigerante",
	"Weld the hull patch": "Soldar el parche del casco",
	"NAV STATION": "PUESTO DE NAVEGACIÓN",
	"GROW RACK": "ESTANTERÍA DE CULTIVO",
	"CARGO CLAMP": "ABRAZADERA DE CARGA",
	"COOLANT LOOP": "CIRCUITO REFRIGERANTE",
	"WORK ORDER": "ORDEN DE TRABAJO",
	"GO TO %s": "VE A %s",
	"DONE": "HECHO",
	"NEEDS  %d x %s  (you have %d)": "NECESITA  %d x %s  (tienes %d)",
	"%s   —   needs %d x %s  (you have %d)      %s":
		"%s   —   necesita %d x %s  (tienes %d)      %s",
	"[E]  %s   (+%d pod parts)      %s": "[E]  %s   (+%d piezas de la cápsula)      %s",

	# ---------------------------------------------------------- escape pod
	"ESCAPE POD READY": "CÁPSULA LISTA",
	"[E]  Load into the pod: %s   (+%d)      %s": "[E]  Cargar en la cápsula: %s   (+%d)      %s",
	"%d pod parts": "%d piezas de cápsula",
	"%d x %s": "%d x %s",
	"POD LOADED   —   +%d parts": "CÁPSULA CARGADA   —   +%d piezas",
	"ESCAPE POD   0 / %d": "CÁPSULA DE ESCAPE   0 / %d",
	"ESCAPE POD   %d / %d": "CÁPSULA DE ESCAPE   %d / %d",
	"ESCAPE POD   COMPLETE": "CÁPSULA   COMPLETA",
	"ESCAPE POD   READY": "CÁPSULA   LISTA",
	"ESCAPE POD   LAUNCH": "CÁPSULA DE ESCAPE   DESPEGUE",
	"ESCAPE POD READY   —   [E] ENTER, OR HIDE BEHIND IT":
		"CÁPSULA LISTA   —   [E] ENTRAR O ESCONDERSE DETRÁS",
	"[E]  Enter the pod": "[E]  Entrar en la cápsula",
	"HIDDEN BEHIND THE POD     —     STAY STILL": "OCULTO TRAS LA CÁPSULA     —     NO TE MUEVAS",
	"IT LEFT IN THE POD": "SE MARCHÓ EN LA CÁPSULA",

	# ---------------------------------------------------------- ship faults
	"FAULT IN %s": "FALLO EN %s",
	"[E]  Repair %s  —  %d of %d      %s": "[E]  Reparar %s  —  %d de %d      %s",
	"REPAIR  [E]  %d/%d   ·   %ds": "REPARAR  [E]  %d/%d   ·   %ds",
	"FAULT FIXED": "FALLO RESUELTO",
	"FAULT EXPIRED": "FALLO CADUCADO",
	"BREAKER TRIP": "SALTO DE DISYUNTOR",
	"SENSOR DRIFT": "DERIVA DE SENSORES",
	"O2 SCRUBBER STALL": "DEPURADOR DE O2 ATASCADO",
	"AIRLOCK SEAL FAULT": "FALLO DE CIERRE DE ESCLUSA",
	"COOLANT LEAK": "FUGA DE REFRIGERANTE",

	# -------------------------------------------------------- hull breach
	"HULL BREACH   —   needs %d x %s  (you have %d)      %s":
		"ROTURA DEL CASCO   —   necesita %d x %s  (tienes %d)      %s",
	"[E]  Weld the breach  —  %d x %s      %s": "[E]  Soldar la rotura  —  %d x %s      %s",
	"SEALED": "SELLADO",

	# ------------------------------------------------------- nav terminals
	"[E]  Close log      %s": "[E]  Cerrar registro      %s",
	"[E]  Read %s  (%s)      %s": "[E]  Leer %s  (%s)      %s",
	"read": "leído",
	"new": "nuevo",
	"[E]  put the log down": "[E]  dejar el registro",

	# ----------------------------------------------------------- desk notes
	"[E]  Close note      %s": "[E]  Cerrar nota      %s",
	"[E]  put the note down": "[E]  dejar la nota",

	# ------------------------------------------------------- run end card
	"SUIT SIGNAL LOST": "SEÑAL DEL TRAJE PERDIDA",
	"[R]  RUN IT AGAIN": "[R]  JUGAR OTRA VEZ",
	"DAY %d     HULL %d     %d/%d JOBS": "DÍA %d     CASCO %d     %d/%d TRABAJOS",
	"TORN FREE   —   %d x %s spent": "TE SOLTASTE   —   %d x %s gastados",
	"IT TOOK SOMETHING   —   %s": "SE LLEVÓ ALGO   —   %s",
	"IT HAS YOU     —     MASH  [E]     (costs 1 material)":
		"TE TIENE     —     MACHACA  [E]     (cuesta 1 material)",

	# -------------------------------------------------------------- manual
	"SHIFT MANUAL": "MANUAL DE TURNO",
	"MOVE   W A S D  walk   ·   mouse  look around   ·   SHIFT  run (loud)   ·   ESC  free the cursor\nUSE   F  suit lamp   ·   B  fit a Battery Pack   ·   Q  throw a Bolt Pack   ·   E  use a locker, a job, the pod, a breach or a fault":
		"MOVER   W A S D  caminar   ·   ratón  mirar alrededor   ·   SHIFT  correr (ruidoso)   ·   ESC  soltar el cursor\nUSAR   F  lámpara del traje   ·   B  poner una Batería   ·   Q  lanzar un Pack de Pernos   ·   E  usar armario, trabajo, cápsula, rotura o fallo",
	"NOISE": "RUIDO",
	"The thing in the walls hears your boots, not your eyes. Walk quiet. Sprint and it chases. The clock line shows your noise.":
		"Lo que vive en las paredes oye tus botas, no tus ojos. Camina en silencio. Esprinta y te persigue. La línea del reloj muestra tu ruido.",
	"standing still": "quieto",
	"walking": "caminando",
	"starting to run": "empezando a correr",
	"sprinting": "esprintando",
	"HULL": "CASCO",
	"Hull integrity starts at 100 and only goes down. Leave any job undone and the hull loses 10 at nightfall. At 0 the run is over. At 80 and above the thing stays in the walls and only shows itself. Below 80 it shows itself in the halls, then chases, then hunts. If it grabs you, mash E to break free: each break costs 1 material, and with nothing to give the run is over.":
		"La integridad del casco empieza en 100 y solo baja. Si dejas un trabajo sin hacer, el casco pierde 10 al caer la noche. Con 0, la partida termina. Con 80 o más, la cosa se queda en las paredes y solo se deja ver. Por debajo de 80 se deja ver en los pasillos, luego persigue y luego caza. Si te agarra, machaca E para soltarte: cada vez cuesta 1 material, y sin nada que dar se acaba la partida.",
	"POD": "CÁPSULA",
	"Each finished job makes 3 pod parts, and all 4 jobs in a shift make 1 Pod Pack. Load them at the ESCAPE POD in the dock with E. When the pod is full the thing comes for it: climb in and it is already inside, so stay out and hide behind the pod. Anywhere else, it takes you.":
		"Cada trabajo terminado da 3 piezas de cápsula, y los 4 trabajos de un turno dan 1 Pack de cápsula. Cárgalos con E en la CÁPSULA DE ESCAPE, en el muelle. Cuando la cápsula esté llena, la cosa vendrá a por ella: si entras, ya está dentro, así que quédate fuera y escóndete detrás de la cápsula. En cualquier otro sitio, te atrapa.",
	"FAULTS": "FALLOS",
	"Now and then a fault opens somewhere on the deck. Walk to its flashing panel and press E on it until it is fixed: the fix pays 2 pod parts. Leave it too long and the hull pays.":
		"De vez en cuando surge un fallo en la cubierta. Ve a su panel intermitente y pulsa E hasta arreglarlo: arreglarlo da 2 piezas de cápsula. Si lo dejas demasiado, el casco lo paga.",
	"LAMP AND STOCK": "LÁMPARA Y EXISTENCIAS",
	"The suit lamp burns its cell down and does not recharge on its own: press B to fit a Battery Pack and fill it. A Battery Pack also seals a hull breach, and the lockers hold less spare stock every shift. With a flat cell the bulb keeps a faint, hard flicker, not enough to light a room.":
		"La lámpara del traje gasta su célula y no se recarga sola: pulsa B para poner una Batería y llenarla. Una Batería también sella una rotura del casco, y los armarios guardan menos existencias de repuesto cada turno. Con la célula agotada, la bombilla deja un parpadeo tenue y fuerte, que no basta para iluminar una sala.",
	"START SHIFT": "EMPEZAR TURNO",
	"ENGLISH": "INGLÉS",
	"ESPAÑOL": "ESPAÑOL",
}
