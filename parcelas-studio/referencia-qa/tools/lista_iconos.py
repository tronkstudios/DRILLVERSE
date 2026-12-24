"""Genera la lista completa de imágenes que necesita DRILLVERSE para que josemi las cree él mismo.

Salida:
  docs/prompts-imagenes/LISTA_COMPLETA.md   la lista para leer, con un prompt por imagen
  docs/prompts-imagenes/lista_iconos.json   la misma lista para la integración (tools/iconos_entrantes.py)

Fuentes: Icons.lua (claves y orden), los PNG que ya existen en assets/icons, las hojas 02-08 de
docs/prompts-imagenes (descripciones ya escritas), MineralSprites.lua y las propuestas de
docs/minas-interiores, docs/combate-robots y docs/historia.

Uso, desde la raíz del repo:  py tools/lista_iconos.py
"""
import json
import re
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
DOCS = REPO / "docs" / "prompts-imagenes"
ICONS = REPO / "assets" / "icons"
OUT_MD = DOCS / "LISTA_COMPLETA.md"
OUT_JSON = DOCS / "lista_iconos.json"
ROOT_NORMAL = "qa-clasica/assets/icons/chatgpt/normal"
ROOT_XMAS = "qa-clasica/assets/icons/chatgpt/navidad"

# Adornos navideños: se elige uno por icono para que no tape lo que significa.
XMAS = {
    "nieve": "a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it",
    "gorro": "a small red Santa hat with a white pom-pom tilted on the top-left corner",
    "acebo": "a small sprig of green holly with two red berries tucked at the bottom-right, plus a thin snow cap on top",
    "lazo": "a small glossy red ribbon bow tied at the top, plus a few tiny snowflakes",
    "baston": "a thin candy-cane red and white stripe band wrapped around it, plus a thin snow cap on top",
    "luces": "a short string of tiny round Christmas lights (red, green, gold) draped across the top",
}
XMAS_RULE = ("Christmas version of the attached icon. Keep EXACTLY the same object, silhouette, pose, colours, "
             "outline thickness, size and position; only add {deco}. The decoration must be small (at most a fifth "
             "of the icon), must not cover the symbol in the middle, and must follow the same glossy toy style, "
             "navy outline and top-left light. Transparent background, no text.")

items: list[dict] = []


def add(section, file, what, prompt, xmas=None, source=None, key=None, size="1024 × 1024", priority="media",
        exists=False, note=""):
    items.append({
        "section": section, "file": file, "key": key or file[:-4], "what": what, "prompt": prompt,
        "xmas": xmas, "source": source, "size": size, "priority": priority, "exists": exists, "note": note,
    })


# ---------------------------------------------------------------- A. Interfaz que ya existe (solo falta Navidad)
PACK = [  # clave, qué es, adorno
    ("coin", "Moneda: el dinero del juego (HUD, precios, venta)", "gorro"),
    ("bag", "Mochila roja (HUD, inventario)", "nieve"),
    ("power", "Rayo: potencia del taladro", "luces"),
    ("snow", "Copo de nieve (ya es navideño)", None),
    ("drill", "Taladro naranja: botón TALADROS y tienda", "lazo"),
    ("robot", "Cabeza de robot: botón Robots", "gorro"),
    ("mine", "Pico con cristales: Mi mina, picar", "nieve"),
    ("star", "Portapapeles con estrella: misiones y premios", "acebo"),
    ("shop", "Tienda con tejado nevado (ya es navideña)", None),
    ("inventory", "Caja de madera: almacén e inventario", "lazo"),
    ("squad", "Dos robots: tu cuadrilla", "gorro"),
    ("capsule", "Cápsula de robot (huevo)", "nieve"),
    ("xp", "Estrella morada con cinta: experiencia", "acebo"),
    ("chest", "Cofre del tesoro con monedas", "nieve"),
    ("map", "Mapa con chincheta", "acebo"),
    ("sell", "Fajo de billetes verdes: VENDER", "lazo"),
    ("lock", "Candado amarillo cerrado: bloqueado", "nieve"),
    ("up", "Doble flecha verde: mejorar", "nieve"),
    ("home", "Casa nevada (ya es navideña)", None),
    ("gem", "Diamante azul: tienda especial", "luces"),
    ("sword", "Dos taladros cruzados: combate", "nieve"),
    ("gift", "Regalo rojo con lazo dorado", "nieve"),
    ("trophy", "Copa dorada: clasificación", "lazo"),
    ("trade", "Flechas de cambio", "nieve"),
    ("ticket", "Vale morado con estrella", "acebo"),
    ("clock", "Despertador azul", "gorro"),
    ("settings", "Engranaje: ajustes", "nieve"),
    ("music", "Nota musical azul", "gorro"),
    ("cart", "Vagoneta con gemas", "nieve"),
    ("heart", "Corazón rojo", "acebo"),
    ("ore", "Roca con cristales morados", "nieve"),
    ("coins", "Montón de monedas", "gorro"),
]
for key, what, deco in PACK:
    src = f"qa-clasica/assets/icons/pack/Pack/PNG/{key}.png"
    if deco:
        add("A", f"{key}.png", what, None, xmas=deco, source=src, exists=True, priority="alta")
    else:
        add("A", f"{key}.png", what, None, source=src, exists=True, priority="—", note="ya lleva nieve: no hace falta versión de Navidad")
HUD3 = [
    ("close", "X roja: cerrar ventanas", "nieve"), ("arrow", "Flecha amarilla: hacia dónde ir", "baston"),
    ("route", "Banderín y camino: ver ruta", "nieve"), ("menu", "Caja de herramientas: menú del móvil", "lazo"),
    ("alert", "Triángulo rojo: problema", "nieve"), ("info", "Bocadillo azul con interrogación: ayuda", "gorro"),
    ("level", "Escudo con estrella: nivel", "acebo"), ("luck", "Trébol: mejora Suerte", "nieve"),
    ("speed", "Broca con estela: mejora Velocidad", "luces"), ("boost", "Moneda x2: bonus activo", "gorro"),
    ("follow", "Robot con corazón: te acompaña", "gorro"), ("storage", "Estantería de robots: almacén", "nieve"),
    ("scrap", "Llave y martillo: desguazar", "nieve"), ("vault", "Caja fuerte con luna: mina sin conexión", "nieve"),
    ("megavein", "Roca gigante con cristales: Megaveta", "nieve"), ("portal", "Arco de piedra con remolino: portal", "nieve"),
]
for key, what, deco in HUD3:
    add("A", f"{key}.png", what, None, xmas=deco, source=f"qa-clasica/assets/icons/hud3/{key}.png", exists=True, priority="alta")
GEN = [
    ("talk", "Bocadillo con puntos: hablar con Bujía", "gorro"), ("sound", "Altavoz: sonido encendido", "nieve"),
    ("unlock", "Candado verde abierto: desbloqueado", "nieve"), ("zone", "Entrada de mina con flecha: botón MINAS", "luces"),
    ("tap", "Guante tocando: «toca aquí»", "gorro"), ("comfort", "Mano azul: opciones de comodidad", "nieve"),
    ("soundOff", "Nota tachada: sonido apagado", "nieve"),
]
for key, what, deco in GEN:
    src = f"qa-clasica/assets/icons/generados/{key}.png" if key not in ("comfort", "soundOff") else \
        f"qa-clasica/assets/icons/Nuevos/{'sound_off' if key == 'soundOff' else key}.png"
    add("A", f"{key}.png", what, None, xmas=deco, source=src, exists=True, priority="alta")
for key, what, deco in [("noticeBag", "Aviso de mochila llena", "nieve"), ("noticeGift", "Aviso de premio o compra", None),
                        ("noticeBell", "Aviso de información (campana)", "acebo"), ("noticeWarning", "Aviso de problema", "nieve")]:
    if deco:
        add("A", f"{key}.png", what, None, xmas=deco, source=f"qa-clasica/assets/icons/notices/{key}.png", exists=True, priority="alta")
    else:
        add("A", f"{key}.png", what, None, source=f"qa-clasica/assets/icons/notices/{key}.png", exists=True, priority="—",
            note="un regalo ya es navideño")
add("A", "nut.png", "Tuerca: segunda moneda (robots)", None, xmas="gorro", source="qa-clasica/assets/icons/caramelo/nut.png", exists=True, priority="alta")
add("A", "check.png", "Visto bueno verde: hecho", None, xmas="nieve", source="qa-clasica/assets/icons/caramelo/check.png", exists=True, priority="alta")
for key, what in [("advent", "Calendario de adviento"), ("advent_closed", "Casilla cerrada"), ("advent_today", "Casilla de hoy"),
                  ("advent_open", "Casilla abierta"), ("advent_big", "Premio gordo del último día")]:
    add("A", f"{key}.png", what, None, source=f"qa-clasica/assets/icons/Nuevos/{key}.png", exists=True, priority="—",
        note="ya es navideño; falta solo meterlo en el juego (lo hago yo)")

# ---------------------------------------------------------------- B. Huecos de hoy (hojas 02 a 07)
SHEETS = {
    "02_atlas5_habilidades.md": ("B1 Habilidades", False, "alta"),
    "03_atlas6_hud_que_falta.md": ("B2 HUD que falta", True, "alta"),
    "04_atlas7_robots_rareza.md": ("B3 Robots y rareza", False, "media"),
    "05_atlas8_zonas.md": ("B4 Zonas y mapa", False, "media"),
    "06_atlas9_premios_coleccion.md": ("B5 Premios y colección", True, "media"),
    "07_atlas10_celebracion.md": ("B6 Efectos de celebración", False, "media"),
}
XMAS_CYCLE = ["nieve", "gorro", "acebo", "lazo", "luces"]
for name, (section, xmas, prio) in SHEETS.items():
    text = (DOCS / name).read_text(encoding="utf-8")
    rows = re.findall(r"^\| *(\d+) *\| *`([^`]+\.png)` *\|([^\n]*)", text, re.M)
    block = text[text.index("```") + 3:]
    block = block[:block.index("```")]
    lines = dict((int(n), d.strip()) for n, d in re.findall(r"^(\d+)\. (.+)$", block, re.M))
    for n, file, rest in rows:
        cells = [c.strip(" `") for c in rest.split("|") if c.strip()]
        cells = [c for c in cells if ".lua" not in c and "Service" not in c] or [file]
        what = max(cells, key=len)
        desc = lines[int(n) + 1]
        white = section.startswith("B6")
        deco = None
        if xmas and file not in ("santaHat.png", "snowTrail.png"):
            deco = XMAS_CYCLE[int(n) % len(XMAS_CYCLE)]
        add(section, file, what, desc, xmas=deco, priority=prio,
            note="forma blanca sobre transparente: el juego la tiñe" if white else "")

# B7 marcos y fondos: tamaños propios, prompts en la hoja 08
text = (DOCS / "08_marcos_botones_fondos.md").read_text(encoding="utf-8")
for files, size, _, what in re.findall(r"^\| `([^|]+)` \| ([^|]+) \| ([^|]+) \| ([^|]+) \|", text, re.M):
    names = re.findall(r"(\w+\.png)", files.replace("…", ""))
    if "cardRarity1.png" in names:
        names = [f"cardRarity{k}.png" for k in range(1, 7)]
    for file in names:
        add("B7 Marcos y botones", file, what.strip(), "Ver el prompt de su grupo en 08_marcos_botones_fondos.md.",
            size=size.strip(), priority="baja")

# ---------------------------------------------------------------- C. Lo previsto
def new(section, file, what, desc, deco=None, prio="media", note=""):
    add(section, file, what, desc, xmas=deco, priority=prio, note=note)

C1 = "C1 Viajes y botones grandes"
new(C1, "travelDrills.png", "Botón TALADROS: viajar a la tienda de taladros", "a chunky orange cordless drill flying forward with a short swirl of blue teleport sparkles behind it", "lazo", "alta")
new(C1, "travelSell.png", "Botón VENDER: viajar al puesto de venta", "a green market stall awning over a pile of gold coins, with a short swirl of blue teleport sparkles", "nieve", "alta")
new(C1, "travelMines.png", "Botón MINAS: ir a tu mina", "a wooden mine entrance in a rocky mountain with a small mine cart rolling in, plus a short swirl of blue teleport sparkles", "luces", "alta")
new(C1, "travelHome.png", "Volver a la plaza", "a small blocky plaza fountain with a short swirl of blue teleport sparkles", "nieve", "media")
new(C1, "teleport.png", "Teletransporte (efecto del viaje)", "a round swirl of glowing cyan and white teleport sparkles shaped like a ring with motion streaks", None, "media")

C2 = "C2 Minas dentro de la montaña"
for k, (floor, look) in enumerate([
    ("Galería Pedrusca", "grey pebbles and green moss"), ("Cueva de Setas", "red spotted mushrooms"),
    ("Gruta de Coral", "pink coral and shells"), ("Cantera Honda", "stacked granite blocks and a pickaxe"),
    ("Caverna de Cristal", "purple and cyan crystals"), ("Mina Abandonada", "old wooden beams and a lantern"),
    ("Gruta Helada", "ice blocks and icicles"), ("Cámara de Magma", "glowing orange lava cracks"),
    ("Tumba del Faraón", "sandstone blocks and a golden scarab"), ("Cielo Hueco", "little clouds and a floating rock"),
    ("Fábrica Enterrada", "gears and green circuit boards"), ("Núcleo de la Tormenta", "dark storm cloud and a yellow lightning bolt")], 1):
    new(C2, f"floor{k:02d}.png", f"Insignia de la planta {k}: {floor}",
        f"a round dark stone medallion (badge for underground mine floor {k}) showing {look}; a chunky arrow pointing down is engraved on the rim. No numbers.", None, "alta" if k <= 4 else "media")
new(C2, "elevator.png", "Montacargas (viajar entre plantas)", "a sturdy yellow mine elevator cage hanging from a thick cable, with a small up arrow and a small down arrow on its side panel", "luces", "alta")
new(C2, "floorDown.png", "Bajar a la planta siguiente", "a big glossy green arrow pointing down into a square hole in blocky rock", "nieve", "alta")
new(C2, "floorUp.png", "Subir al vestíbulo", "a big glossy blue arrow pointing up out of a square hole in blocky rock", "nieve", "alta")
new(C2, "floorLocked.png", "Planta cerrada (falta potencia)", "a heavy wooden mine door with iron bands and the yellow padlock of the pack hanging on it", "nieve", "alta")
new(C2, "floorDone.png", "Planta terminada", "a round dark stone medallion with a big green check mark and three small gold sparkles", None, "media")
new(C2, "rowComplete.png", "¡Fila completa! (6 rocas seguidas de una fila)", "a neat row of five small blocky rocks with a golden ribbon banner running across them and sparkles", None, "media")
new(C2, "lobby.png", "Vestíbulo de tu mina", "a cosy mine lobby: a wooden arch with a hanging lantern and a small mine cart, warm light", "luces", "media")

C3 = "C3 Renacer"
new(C3, "rebirth.png", "Renacer (botón y aviso)", "a shiny orange drill bit inside a thick circular purple (#9654ED) arrow loop, with small gold sparkles, meaning 'start again stronger'", "gorro", "alta")
new(C3, "rebirthPoint.png", "Punto de renacer (moneda del Taller del Renacer)", "a glowing purple hexagonal gem coin with a small circular arrow engraved on it", "gorro", "alta")
new(C3, "rebirthBadge.png", "Rótulo «Renacido ×N»", "a purple and gold shield badge with a circular arrow on it and a tiny crown on top; leave the centre plain so the game can write the number", None, "media")
for file, what, desc in [
    ("rbDrillSpeed.png", "Taladro veloz (+golpes por segundo)", "an orange drill with three thick speed lines and a small purple circular arrow badge in the corner"),
    ("rbStrongArm.png", "Brazo fuerte (+daño)", "a chunky blocky arm flexing a bicep while holding a small drill, with a small purple circular arrow badge in the corner"),
    ("rbBigBag.png", "Mochila grande (+capacidad)", "the red backpack of the pack, bigger and overflowing with gems, with a small purple circular arrow badge in the corner"),
    ("rbSeller.png", "Buen vendedor (+al vender)", "a stack of gold coins with a green up arrow, with a small purple circular arrow badge in the corner"),
    ("rbLuckNose.png", "Olfato de la suerte (+Bloques de la Suerte)", "a small rainbow lucky cube with a four-leaf clover on its face, with a small purple circular arrow badge in the corner"),
    ("sellBonus.png", "Bonificación al vender por renacer", "a gold coin with a small purple circular arrow and a plus sign sparkle")]:
    new(C3, file, what, desc, "nieve", "alta")

C4 = "C4 Bloque de la Suerte"
new(C4, "luckyBlock.png", "Bloque de la Suerte", "a glowing rainbow-striped cube block with a big white question mark symbol on its front face (a symbol, not a letter) and sparkles around it", "lazo", "alta")
new(C4, "luckyBlockOpen.png", "Bloque de la Suerte abriéndose", "the rainbow lucky cube split open with bright light and confetti bursting out of the top", None, "alta")
new(C4, "luckyOdds.png", "Premios y probabilidades", "a small rainbow lucky cube next to a short white list card with three coloured bars of different lengths (no writing)", None, "alta")
new(C4, "luckyPity.png", "Seguro del Bloque (a las 500 rocas)", "a small rainbow lucky cube protected by a round blue shield with a check mark", None, "media")
for file, what, desc in [
    ("lbCoinSack.png", "Premio: saco de monedas", "a fat brown cloth sack tied with rope, overflowing with gold coins"),
    ("lbOreRain.png", "Premio: lluvia de menas", "several small colourful blocky gems falling like rain from a little cloud"),
    ("lbTurbo.png", "Premio: turbo de picar (3 min)", "an orange drill with flames behind it and a small stopwatch"),
    ("lbNutsTicket.png", "Premio: tuercas y vale", "three steel hex nuts next to a purple ticket with a star")]:
    new(C4, file, what, desc, None, "alta")
for k in range(1, 13):
    new(C4, f"prism{k:02d}.png", f"Mineral prismático de la planta {k}",
        f"a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor {k} "
        f"(1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, "
        f"9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle", None, "media",
        note="mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)")
for k, tramo in [(1, "Superficie (plantas 1-4)"), (2, "Subsuelo (plantas 5-8)"), (3, "Abismo (plantas 9-12)")]:
    new(C4, f"tipRainbow{k}.png", f"Broca exclusiva de arcoíris, tramo {tramo}",
        f"a shiny drill bit tip with rainbow stripes, variant {k} of 3 (1 pastel rainbow, 2 deep rainbow, 3 neon rainbow on dark metal)", None, "media")
new(C4, "prismDrill.png", "Taladro exclusivo «Prisma»", "a premium cordless drill made of clear rainbow crystal with a glowing prism bit", None, "media")

C5 = "C5 Robots de combate, PvE y PvP"
for file, name, desc in [
    ("bbPumpumPiston", "Pumpum Pistón", "a tall blocky piston robot with stick legs holding a wooden mallet, jumping"),
    ("bbCangrejoMartillejo", "Cangrejo Martillejo", "a square crab robot with two hammer claws and eyes on antennae"),
    ("bbTostadoraVoladora", "Tostadora Voladora", "a toaster with seagull wings and bird feet, a slice of toast popping out"),
    ("bbCapibarraHierro", "Capibarra de Hierro", "a calm blocky capybara with an iron bar on its shoulder and an orange on its head"),
    ("bbBrocodriloBarrenero", "Brocodrilo Barrenero", "a blocky crocodile whose snout is a drill bit, wearing a miner helmet"),
    ("bbSaxofanteTurbina", "Saxofante Turbina", "a blocky elephant whose trunk is a saxophone-turbine"),
    ("bbPinguinoTaladrino", "Pingüino Taladrino", "a blocky penguin with a drill on its beak, sliding on ice"),
    ("bbGalloBobinon", "Gallo Bobinón Galáctico", "a blocky rooster made of a Tesla coil wearing an astronaut helmet, small sparks"),
    ("bbPizzapulpo", "Pizzapulpo Supremo", "a blocky octopus with pizza-cutter arms wearing a pizza as a cape")]:
    new(C5, f"{file}.png", f"Brainbot: {name} (retrato)", f"portrait icon of an original funny robot character: {desc}. Friendly face, not scary", "gorro", "media",
        note="propuesta sin aprobar (docs/combate-robots)")
for file, name, desc in [
    ("foeCangrejito", "Cangrejito Tuerca", "a tiny square crab with a hex nut on its back, jumping"),
    ("foeJabali", "Jabalí Tostador", "a blocky boar with a toaster for a nose, charging"),
    ("foeAbejorro", "Abejorro Remache", "a round bumblebee robot shooting a small screw"),
    ("foeTortuga", "Tortuga Yunque", "a blocky turtle whose shell is an anvil"),
    ("foeTopo", "Topo Chispas", "a blocky mole popping out of a hole with tiny sparks"),
    ("foeSeta", "Seta Petardo", "a running mushroom with a little fuse on its cap, cartoon, not scary"),
    ("foeGallina", "Gallina Bobina", "a blocky hen with a small coil on her head sending a blue shield beam"),
    ("foeReyPinzon", "Rey Pinzón (jefe)", "a giant square crab with a crown made of hex nuts, big but friendly-grumpy")]:
    new(C5, f"{file}.png", f"Bicho: {name}", f"portrait icon of a grumpy cube creature (to calm down, not to kill): {desc}", None, "media",
        note="propuesta sin aprobar")
for file, what, desc in [
    ("modeMelee.png", "Modo cerca (choque)", "a chunky boxing glove made of metal plates with impact lines"),
    ("modeRanged.png", "Modo lejos", "a toy target with a small bolt flying towards its centre"),
    ("modeShield.png", "Modo escudo", "a round blue metal shield with a bright rim"),
    ("pilot.png", "Pilotar el robot", "a small seat with a joystick inside a robot cockpit window"),
    ("attack.png", "Golpe", "a small drill bit hitting with a star-shaped impact"),
    ("dodge.png", "Esquivar", "a curved arrow swooshing sideways with motion lines"),
    ("guard.png", "Guardia", "two small arms crossed in front of a shield shape"),
    ("pvpOn.png", "PvP activado (voluntario)", "two small drill bits crossed over a red round badge"),
    ("pvpOff.png", "PvP apagado (pacífico)", "a white dove-shaped badge over a soft green round badge"),
    ("extraction.png", "Punto de extracción", "a glowing green beam of light going up from a round pad with an up arrow"),
    ("celestialPiece.png", "Pieza celestial", "a glowing gold and cyan robot gear part with a tiny star"),
    ("celestialMerchant.png", "Mercader Celestial", "a small floating market stall made of clouds with a gold star sign"),
    ("hologram.png", "Holograma del robot", "a translucent cyan robot head made of scan lines"),
    ("silo.png", "Silo de minerales (robots de granja)", "a small round farm silo filled with colourful blocky gems"),
    ("forgive.png", "Perdonar", "two hands shaking, with a small heart"),
    ("loot.png", "Saquear la mochila", "an open red backpack with gems falling out and a small hand grabbing one"),
    # PvE implementado el 19-12 (Config/Pve, Config/Brainbots, BrainbotController): lo que pinta y aún no tiene icono.
    ("pveScrap.png", "Chatarra salvaje (botín del PvE, para mejorar Brainbots)", "a small pile of bent metal plates, springs and bolts with a sparkle"),
    ("pveCore.png", "Núcleo de criatura (élites y jefes; mejora final del Brainbot)", "a glowing orange hexagonal energy core inside a little metal cage"),
    ("pveTrophy.png", "Trofeo de bicho (álbum: +2 % de daño por especie)", "a small bronze cup with a cube crab silhouette on it"),
    ("pveTrophyShiny.png", "Trofeo brillante (bicho brillante, 2 %)", "a small gold cup with a cube crab silhouette and rainbow sparkles"),
    ("pveElite.png", "Bicho élite (marca sobre el nombre)", "a bold gold star badge with a tiny angry eyebrow"),
    ("pveBoss.png", "Jefe del campamento (aviso y mapa)", "a red round badge with a small gold crown on a crab claw"),
    ("pveHunt.png", "Cacería: oleadas en el campamento", "a horn instrument blowing with three small wave lines"),
    ("pveShieldBuff.png", "Escudo de la Gallina Bobina sobre un aliado", "a cyan bubble shield with a small coil spark on top"),
    ("pveSafe.png", "Punto seguro: vuelves aquí al caer, sin perder nada", "a green round pad with a small heart and an up arrow"),
    ("bbWorkshop.png", "Taller de Brainbots (cartel y botón de la tienda)", "a small workshop with a wrench sign and a cube robot head in the window"),
    ("bbSpecial.png", "Especial del Brainbot (botón R / Y)", "a cube robot fist glowing with a purple star burst"),
    ("bbUpgrade.png", "Mejorar Brainbot", "a cube robot head with a green up arrow and a small bolt"),
    ("bbPaint.png", "Pintura de Brainbot (premio del jefe)", "a paint bucket with a crab-shell pattern drip"),
    ("pinPveCamp.png", "Chincheta del mapa: campamento de bichos", "a round orange map pin with a small cube crab inside")]:
    new(C5, file, what, desc, "nieve" if file.startswith(("mode", "pilot", "bbWorkshop", "bbSpecial")) else None,
        "alta" if file.startswith(("pveScrap", "pveCore", "bbWorkshop", "bbSpecial", "pinPveCamp")) else "media",
        note="PvE implementado en archivos, sin probar en Studio" if file.startswith(("pve", "bb", "pinPve")) else "propuesta sin aprobar")

C6 = "C6 Historia y personajes"
for file, name, desc in [
    ("charBujia", "Jefa Bujía", "a cheerful blocky mechanic woman with a spark-plug shaped hat and goggles, big grin"),
    ("charChispa", "Chispa (aprendiz)", "a small blocky apprentice kid with a yellow helmet and a tiny spark floating above"),
    ("charAzadon", "Abuelo Azadón", "a kind old blocky miner with a white beard, a miner helmet with a lamp and a pickaxe"),
    ("charNubarron", "Nubarrón (Señor de la Tormenta)", "a sad but kind robot shaped like a dark storm cloud with blue eyes and a tiny lightning bolt"),
    ("charCandil", "Tío Candil", "a blocky old cart driver with a big moustache and a lantern"),
    ("charCubo", "Cubo gruñón", "a grumpy stone cube creature with eyebrows, cute, not scary")]:
    new(C6, f"{file}.png", f"Retrato: {name}", f"head-and-shoulders portrait icon inside a round frame: {desc}", "gorro", "alta" if file == "charBujia" else "media",
        note="Bujía ya existe en 3D: copia su aspecto del juego; el resto es propuesta sin aprobar (docs/historia)")
new(C6, "storyCart.png", "La vagoneta de Tío Candil", "a wooden mine cart with a lantern hanging at the front, on a short piece of rail", "nieve", "media")
new(C6, "storyCompass.png", "Diario o misión de historia", "a leather journal with a compass on the cover", "acebo", "media")

C7 = "C7 Taladros (los 14)"
for k, (name, look) in enumerate([
    ("Taladrito", "a tiny yellow toy hand drill"), ("Taladro de mano", "a small orange cordless drill"),
    ("Taladro eléctrico", "a blue electric drill with a cable"), ("Taladro marino", "a teal drill with a little anchor decal and bubbles"),
    ("Perforadora", "a heavy red rotary hammer drill"), ("Taladro de cuarzo", "a drill with a pink quartz crystal bit"),
    ("Taladro de vapor", "a brass steampunk drill puffing steam"), ("Rompehielos", "an ice-blue drill with a frost bit"),
    ("Taladro de magma", "a black drill with glowing lava cracks"), ("Barrena del faraón", "a gold and turquoise Egyptian-style drill"),
    ("Taladro láser", "a white sci-fi drill firing a red laser beam"), ("Barrena Titán", "a huge grey titan drill with rivets"),
    ("Taladro de tormenta", "a violet drill crackling with lightning"), ("Barrena Infinita", "a legendary rainbow drill with a glowing star core")], 1):
    new(C7, f"drill{k:02d}.png", f"Taladro {k}: {name}", f"{look}, seen in three-quarter view, bit pointing up-right", "lazo" if k <= 4 else None, "media")

C8 = "C8 La Estirpe (rasgos, talentos y mutadores)"
for file, name, desc in [
    ("traitGolpeDoble", "Broca Gemela", "two drill bits side by side spinning"), ("traitCadena", "Eslabón Saltarín", "a chain link jumping between two rocks"),
    ("traitOnda", "Núcleo Sísmico", "a round core sending out a shock wave ring"), ("traitIman", "Imán de Menas", "a red horseshoe magnet pulling small gems"),
    ("traitTurbo", "Motor Turbo", "a small engine with a turbo fan and flame"), ("traitBrujula", "Brújula de la Suerte", "a gold compass with a four-leaf clover needle"),
    ("traitTuercaOro", "Tuerca de Oro", "a shiny gold hex nut"), ("traitCritico", "Punta de Diamante", "a drill bit with a diamond tip and a star impact"),
    ("talentFuerte", "Brazo de Hierro", "an iron blocky arm flexing"), ("talentVeloz", "Manos Rápidas", "two blocky hands with speed lines"),
    ("talentSuertudo", "Nacido con Estrella", "a baby star with a clover"), ("talentCapataz", "Jefe de Cuadrilla", "a foreman helmet over two small robots"),
    ("talentMercader", "Ojo de Mercader", "a monocle in front of a gold coin"), ("talentSabio", "Aprendiz Aplicado", "an open book with a lightbulb"),
    ("talentMochilero", "Espalda de Mula", "a huge backpack on a little cart"), ("mutGigantes", "Menas gigantes", "one giant gem next to a tiny one"),
    ("mutDorada", "Niebla dorada", "golden fog with sparkles around a gem"), ("mutDura", "Roca vieja", "an old cracked mossy rock block"),
    ("mutFiebre", "Fiebre de cápsulas", "a capsule with a thermometer and a down price arrow"), ("mutEco", "Eco de los antepasados", "a faded old miner helmet with echo rings")]:
    new(C8, f"{file}.png", name, desc, None, "baja")

C9 = "C9 Avisos nuevos"
for file, what, desc in [
    ("noticeLevel.png", "Subes de nivel", "a purple shield with a gold star and a big up arrow"),
    ("noticeZone.png", "Zona o planta abierta", "a mine entrance with its door swinging open and light coming out"),
    ("noticeBagHalf.png", "Mochila casi llena", "the red backpack half full with a small yellow warning dot"),
    ("noticeRobot.png", "Robot nuevo", "a blue robot head popping out of an opened capsule"),
    ("noticeRare.png", "Mineral raro encontrado", "a glowing gem with a burst of rays behind it"),
    ("noticeQuest.png", "Encargo cumplido", "a clipboard with a big green check"),
    ("noticeDaily.png", "Premio del día listo", "a small advent calendar door glowing"),
    ("noticeFriend.png", "Ha entrado un amigo", "two smiling round faces with a small heart"),
    ("noticeEvent.png", "Empieza un evento", "a trumpet with confetti"),
    ("noticeLucky.png", "¡Bloque de la Suerte!", "the rainbow lucky cube with sparkles")]:
    new(C9, file, what, f"notification badge icon: {desc}, on a round soft-coloured backing like the attached notice icons", "nieve", "alta" if "Level" in file or "Zone" in file else "media",
        note="adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia")

C10 = "C10 Logros"
for file, what, desc in [
    ("achFirstRock", "Primera roca", "a small rock cracked in two with a star"), ("achFirstSale", "Primera venta", "a single gold coin going into a hand"),
    ("achFirstDrill", "Primer taladro comprado", "a small drill with a ribbon"), ("achRocks100", "100 rocas", "a pile of small rocks with a bronze ribbon"),
    ("achRocks1000", "1000 rocas", "a mountain of rocks with a silver ribbon"), ("achRocks10000", "10 000 rocas", "a huge mountain of rocks with a gold ribbon"),
    ("achZone4", "Llegar a la planta 4", "a mine entrance with a bronze star"), ("achZone8", "Llegar a la planta 8", "a lava mine entrance with a silver star"),
    ("achZone12", "Llegar a la planta 12", "a storm mine entrance with a gold star"), ("achFirstRobot", "Primer robot", "a robot head with a ribbon"),
    ("achFirstRebirth", "Primer renacer", "the purple circular arrow with a ribbon"), ("achLucky", "Primer Bloque de la Suerte", "the rainbow cube with a ribbon"),
    ("achAlbum", "Álbum completo", "an open album book with a gold crown"), ("achFriend", "Jugar con un amigo", "two robot heads side by side with a heart")]:
    new(C10, f"{file}.png", f"Logro: {what}", f"round achievement medal: {desc}, golden rim", None, "baja",
        note="si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512")

C11 = "C11 Mejoras con dibujo propio"
for file, what, desc in [
    ("upPower.png", "Mejora Potencia del taladro", "the yellow lightning bolt over a drill bit with a small green up arrow"),
    ("upSpeed.png", "Mejora Velocidad", "a drill bit with speed lines and a small green up arrow"),
    ("upBag.png", "Mejora Mochila", "the red backpack with a small green up arrow"),
    ("upLuck.png", "Mejora Suerte", "a four-leaf clover with a small green up arrow"),
    ("mineLevel.png", "Mi mina: nivel", "a pickaxe over a rock with a small green up arrow"),
    ("mineSlots.png", "Mi mina: huecos de robots", "three empty robot docking pads, one with a robot"),
    ("mineRespawn.png", "Mi mina: rocas más rápidas", "a rock with a clock and a circular arrow"),
    ("mineEscort.png", "Mi mina: acompañantes", "a robot following a small footprint trail with a heart")]:
    new(C11, file, what, desc, "nieve", "alta")
for file, what, desc in [("skinNeon.png", "Broca Neón", "a drill bit glowing cyan neon"), ("skinPionera.png", "Broca Pionera", "a golden pioneer drill bit with a tiny flag")]:
    new(C11, file, what, desc, None, "baja", note="aspectos de pago: solo si se aprueba la tienda")

C12 = "C12 Regiones, mapa y Caja Fuerte"
REG_NOTE = "propuesta sin aprobar (docs/regiones/PLAN.md)"
for file, what, desc, deco, prio in [
    ("regionBosque.png", "Insignia de la región 1: Bosque Pedrusco (mapa del mundo)", "a round region badge showing a cosy green forest of blocky oak and pine trees with a giant old oak in the middle and a grey rocky mountain behind it with a small mine entrance", None, "alta"),
    ("regionSetas.png", "Insignia de la región 2: Valle de las Setas Gigantes", "a round region badge showing a valley of giant glowing blue and pink mushrooms as tall as houses, with a small purple crystal mountain and a smoking blocky volcano behind", None, "alta"),
    ("regionTormenta.png", "Insignia de la región 3: Tierras de la Tormenta", "a round region badge showing sand dunes with a broken sandstone pillar, a small floating rock island above, and a dark purple storm cloud with a yellow lightning bolt over a peak", None, "alta"),
    ("regionDone.png", "Región terminada", "the same round region badge shape with a big green check mark, a small gold crown on top and gold sparkles", None, "media"),
    ("regionBook.png", "Libro de la región (objetivos para pasar a la siguiente)", "a thick green leather adventure book with a small gold leaf emblem on the cover, a red ribbon bookmark and a tiny pickaxe tucked in its strap", "acebo", "alta"),
    ("pinMine.png", "Chincheta del mapa: boca de mina", "a round brown map pin with a small wooden mine entrance in a grey mountain inside", None, "alta"),
    ("pinCamp.png", "Chincheta del mapa: campamento de la región", "a round green map pin with a small campfire and a tent inside", None, "alta"),
    ("pinSeller.png", "Chincheta del mapa: vendedor", "a round green map pin with a small gold coin and a market stall awning inside", None, "alta"),
    ("pinVault.png", "Chincheta del mapa: Caja Fuerte", "a round dark blue map pin with a small round steel vault door with a gold handle inside", None, "alta"),
    ("pinRobots.png", "Chincheta del mapa: tus robots trabajando en esa mina", "a round light blue map pin with a small friendly robot head wearing a mining helmet inside", None, "media"),
    ("pinNpc.png", "Chincheta del mapa: personaje con misión", "a round orange map pin with a big bold white exclamation mark inside", None, "media"),
    ("pinBoss.png", "Chincheta del mapa: jefe de la región", "a round red map pin with a small grumpy stone cube face with a tiny crown inside", None, "media"),
    ("pinPve.png", "Chincheta del mapa: zona de bichos (PvE)", "a round purple map pin with two small crossed wooden swords and a paw print inside", None, "media"),
    ("waypoint.png", "Poste de viaje descubierto (viajar desde el mapa)", "a wooden signpost with a glowing cyan crystal on top and a short swirl of blue teleport sparkles", "luces", "alta"),
    ("waypointOff.png", "Poste de viaje sin descubrir", "the same wooden signpost with a dull grey crystal on top, no sparkles, slightly desaturated", None, "media"),
    ("travelBack.png", "Botón «Volver» después de vender", "a big glossy blue curved arrow turning back towards a small mine entrance, with a short swirl of blue teleport sparkles", "nieve", "alta"),
    ("vaultOres.png", "La Caja Fuerte de minerales (reserva de los robots)", "a huge chunky steel safe with a round vault door half open, a gold wheel handle, and glowing colourful gems and ore chunks spilling out", "lazo", "alta"),
    ("vaultDeposit.png", "Aviso: un robot ha guardado minerales en la Caja Fuerte", "a small mine cart full of colourful gems rolling into a round steel vault door, with a green plus sparkle", None, "alta"),
    ("vaultFull.png", "Aviso: Caja Fuerte llena", "the chunky steel safe so full of gems that the door bulges, with a small yellow warning dot", None, "media"),
    ("robotAssign.png", "Dejar un robot trabajando en esta mina", "a friendly blue robot with a mining helmet walking into a wooden mine entrance, with a small green arrow pointing in", None, "alta"),
    ("charBellota.png", "Retrato: Don Bellota (vendedor del Bosque)", "portrait bust of a short cheerful shopkeeper wearing a big acorn-shaped hat and a green apron, holding a gold coin, squirrel-like bushy eyebrows", None, "media"),
    ("charChampi.png", "Retrato: Champi (vendedor del Valle)", "portrait bust of a small friendly mushroom person with a wide blue glowing spotted cap and a tiny shop counter, sleepy smile", None, "baja"),
    ("charPila.png", "Retrato: Pila (vendedora de las Tierras de la Tormenta)", "portrait bust of a small cute robot shaped like a yellow and black battery, with a little lightning bolt on the chest and big round eyes", None, "baja"),
    ("charTrufa.png", "Retrato: Doña Trufa (Monte Seta)", "portrait bust of a kind old lady with a red spotted mushroom hat and a little basket of glowing spores", None, "media"),
    ("charPercebe.png", "Retrato: Capitán Percebe (Cascada del Lago)", "portrait bust of a jolly lake captain with a blue sailor cap, a big moustache and a pearl in his hand", None, "media"),
    ("charBarreno.png", "Retrato: Barreno (Cantera del Roble)", "portrait bust of a strong quarry worker with an orange hard hat, a half-burnt rolled map under the arm and a big drill on the shoulder", None, "media"),
    ("bossCantero.png", "Jefe del Bosque: Gran Cantero", "a huge grumpy blocky stone golem made of mossy granite cubes, with glowing amber eyes and small trees growing on its shoulders", None, "media"),
    ("bossMagma.png", "Jefe del Valle: Rey Magma", "a big grumpy blocky golem of black obsidian with glowing orange lava cracks and a small lava crown", None, "baja"),
    ("heartPiece.png", "Trozo del corazón de Nubarrón (premio de cada jefe)", "a glowing light blue heart-shaped gem piece with a jagged edge and tiny storm cloud swirls inside", None, "baja"),
    ("diaryPage.png", "Página del diario de Azadón (coleccionable)", "an old torn yellowed paper page with a tiny drawing of a pickaxe and a robot cloud, rolled at one corner", None, "baja")]:
    new(C12, file, what, desc, deco, prio, note=REG_NOTE)

# ---------------------------------------------------------------- C13. Todo con icono (recompensas y diálogos, 19-12)
C13 = "C13 Recompensas, diálogos y avisos que salían sin dibujo"
BUST = "portrait bust inside a round golden medallion frame, exactly like the other character portraits (charBujia, charAzadon), blocky toy character: "
for file, what, desc, deco, prio in [
    ("charLumi.png", "Retrato: Lumi (cuevas de amatista)", BUST + "a smiling young scientist with long purple hair, brass goggles on the forehead, a white lab coat over a dark purple shirt, holding a glowing violet crystal", None, "alta"),
    ("charNilo.png", "Retrato: Nilo (glaciar)", BUST + "a cheerful mountain guide with blond hair under a red and white wool beanie, a light blue puffy jacket, a red scarf and a small snowflake pin", None, "alta"),
    ("charFragua.png", "Retrato: Fragua (volcán)", BUST + "a strong friendly blacksmith with reddish-brown hair, a big moustache, dark goggles on the forehead, a brown leather apron, holding a chunky toy hammer", None, "alta"),
    ("charDuna.png", "Retrato: Arqueóloga Duna (desierto)", BUST + "an archaeologist with dark brown hair, a sand-coloured explorer hat, a khaki vest, a teal scarf, holding a rolled treasure map", None, "alta"),
    ("charBrisa.png", "Retrato: Pilota Brisa (islas del cielo)", BUST + "a happy aviator with long golden hair, a brown leather pilot cap with goggles, a pink jacket, a white flying scarf and a little paper pinwheel", None, "alta"),
    ("charChatarron.png", "Retrato: Chatarrón (chatarrería)", BUST + "a big chunky friendly robot made of green and grey scrap panels, a single antenna, round glowing green eyes, holding a wrench", None, "alta"),
    ("charVoltio.png", "Retrato: Voltio (tormenta)", BUST + "an eccentric inventor with spiky electric light-blue hair, round glasses, a dark navy coat, holding a small glowing copper coil with tiny sparks", None, "alta"),
    ("crateChatarra.png", "Caja de robot: Caja de Chatarra", "a closed chunky square crate made of riveted rusty orange-brown metal plates, a golden band across the middle and a small robot-head emblem on the front", "lazo", "alta"),
    ("crateEngranajes.png", "Caja de robot: Caja de Engranajes", "a closed chunky square crate made of polished steel-blue metal, golden gears on the corners, a golden band across the middle and a gear emblem on the front", "lazo", "alta"),
    ("crateEstelar.png", "Caja de robot: Caja Estelar", "a closed chunky square crate in deep violet-blue with tiny star speckles, golden corners, a golden band across the middle and a bright star emblem on the front", "lazo", "alta"),
    ("ecoEra.png", "Eco de la Era: moneda de La Estirpe", "a round turquoise glowing crystal token with a spiral shell shape carved in the middle and one soft ring of light around it, golden rim", None, "alta"),
    ("lbRobots.png", "Premio del Bloque de la Suerte: Robots a tope (x2)", "two happy little robot heads side by side in a burst of yellow energy, with one big green arrow pointing up behind them", None, "alta"),
    ("bossDown.png", "Aviso: jefe derrotado", "a big golden crown with red gems resting on a pile of grey stone cubes, with golden sparkles", None, "alta"),
    ("comboX3.png", "Aviso: combo de minerales iguales", "three identical bright blue gems in a triangle joined by a golden curved ribbon of light, with small sparkles", None, "media"),
    ("chargedRock.png", "Aviso: roca cargada y veta misteriosa", "a chunky grey cube rock with glowing electric yellow cracks and two small lightning bolts coming out of it", None, "media"),
    ("meteorRain.png", "Evento: lluvia de meteoritos", "one big round purple-brown meteor with an orange and yellow flame tail falling diagonally, with two tiny meteors behind it", None, "media"),
    ("mechaReady.png", "Aviso: tu mecha está listo", "bust of a friendly chunky yellow and orange mining mecha like a toy excavator, big round miner helmet with a headlamp, one large cyan visor and a drill arm", None, "media"),
    ("mutLluvia.png", "Mutador de la Era: Lluvia de meteoritos", "three golden star coins falling like shooting stars with short orange tails", None, "media"),
    ("mutCosecha.png", "Mutador de la Era: Buena cosecha", "a small wooden basket overflowing with colourful blocky gems, like a vegetable harvest, with one green leaf", None, "media"),
    ("mutIngravidez.png", "Mutador de la Era: Gravedad baja", "a yellow miner boot with a small white wing floating above a little moon rock, with two light-blue curved lines under it", None, "media")]:
    new(C13, file, what, desc, deco, prio)

# ---------------------------------------------------------------- D. Minerales, tesoros y premios (ya existen)
MS = (REPO / "studio" / "src" / "shared" / "MineralSprites.lua").read_text(encoding="utf-8")
keys = [a or b for a, b in re.findall(r'^\t(?:\["([^"]+)"\]|(\w+)) = \{ \d, \d+ \}', MS, re.M)]
RAR = ["común", "poco común", "raro", "épico"]
for z in range(12):
    for r in range(4):
        add("D", f"{keys[z * 4 + r]}", f"Mineral planta/zona {z + 1}, {RAR[r]}", None, exists=True, priority="—")
    add("D", f"{keys[48 + z]}", f"Mineral planta/zona {z + 1}, legendario", None, exists=True, priority="—")
for k in keys[60:]:
    add("D", k, "Tesoro o premio", None, exists=True, priority="—")


def md() -> str:
    out = []
    w = out.append
    todo = [i for i in items if not i["exists"]]
    xm = [i for i in items if i["xmas"]]
    w("# Lista completa de imágenes de DRILLVERSE")
    w("")
    w("19-12-2026. Generado con `py tools/lista_iconos.py` (no lo edites a mano: si cambia algo, se vuelve a generar).")
    w("")
    w(f"**En total: {len(todo)} imágenes nuevas y {len(xm)} versiones de Navidad.** Las {len([i for i in items if i['exists']])} que ya existen se listan al final para que sepas que no hay que repetirlas.")
    w("")
    w("## Cómo hacerlo")
    w("")
    w("1. **Formato de cada imagen:** PNG cuadrado de 1024 × 1024 px (salvo los marcos de la sección B7, que tienen su tamaño), **fondo transparente de verdad**, un solo dibujo centrado con aire alrededor y **sin texto ni números**.")
    w(f"2. **Dónde dejarlas:** las normales en `{ROOT_NORMAL}/` y las de Navidad en `{ROOT_XMAS}/`, **con el mismo nombre de archivo exacto** de la tabla (respeta mayúsculas). Sin subcarpetas.")
    w("3. **Chat nuevo por sección.** Pega primero el BLOQUE DE ESTILO de abajo y adjunta las referencias. Después pide las imágenes de una en una pegando su prompt. Una por mensaje sale mucho mejor que una hoja de 16.")
    w("4. **Navidad:** en un chat nuevo pega el BLOQUE DE NAVIDAD, adjunta el PNG normal del icono (la columna «Adjunta» dice cuál) y pega su prompt. Si el normal aún no existe, hazlo primero.")
    w("5. **Si el fondo no sale transparente:** pide «Return the same image as a real RGBA PNG with a fully transparent background. Do not change the drawing.» Si sigue mal, pídelo sobre magenta plano (#FF00FF) y yo lo quito.")
    w("6. **Avísame cuando dejes un lote.** No hace falta acabar todo.")
    w("")
    w("## Qué hago yo con ellas")
    w("")
    w("- Ejecuto `py tools/iconos_entrantes.py`: comprueba nombre, tamaño, transparencia y márgenes (avisa si el dibujo toca un borde), quita el magenta si lo hay, recorta y centra cada dibujo con 12 px de aire a 256 px (`assets/icons/chatgpt/listos/`) y monta atlas de 4 × 4 (`AtlasExtra<n>.png`, `AtlasNavidad<n>.png`).")
    w("- El mismo script escribe las copias que el juego pinta sin subir nada: `IconExtra` (64 px, nítidas) y, para los iconos nuevos, `IconSprites` (24 px, por si el juego no permite EditableImage). Las de Navidad van a un juego aparte que `Icons` usa solo mientras `NavidadActiva` esté encendido (fechas en `navidad/Config_Navidad`). En enero vuelven las normales sin tocar nada.")
    w("- Conecto cada clave donde toca (la columna «Uso») y paso las pruebas `qa_iconos`.")
    w("- **No subo nada a Roblox.** Para verlas a 256 px en el juego, el dueño del juego sube los atlas con su cuenta y pega los números en `Icons.ATLAS_EXTRA` y `Icons.ATLAS_NAVIDAD`, en orden. Hasta entonces se ven las copias de 64 px.")
    w("")
    w("## Referencias que hay que adjuntar")
    w("")
    w("- Siempre: `qa-clasica/assets/icons/pack/Pack/Atlas1.png`, `Atlas2.png`, `qa-clasica/assets/icons/hud3/Atlas3.png` y `qa-clasica/assets/icons/generados/Atlas4.png`.")
    w("- Minerales prismáticos: además `qa-clasica/assets/icons/minerales/Minerales1.png` (estilo de los minerales).")
    w("- Avisos: además `qa-clasica/assets/icons/notices/Notificaciones.png`.")
    w("- Retrato de Bujía: una captura de Bujía en el juego.")
    w("")
    w("## BLOQUE DE ESTILO (pegar una vez al empezar cada chat)")
    w("")
    w("```")
    w("I will ask you for game UI icons one by one. Every icon must follow this STYLE and match the attached reference icon sheets exactly.")
    w("STYLE: glossy cartoon toy look for a kids' Roblox mining game (players aged 5+). Thick dark navy outline (#1B2340), the same thickness on every icon (about 8 px at 256 px). Saturated, cheerful colours with a soft gradient, a white highlight at the top-left and a short shadow at the bottom-right. Light always from the top-left. Three-quarter toy volume. Theme: classic blocky cube mining (chunky beveled cubes, drills, mine carts, helmets, friendly robots). Friendly shapes only: no skulls, no blood, no real weapons, no scary faces. No logos, no Robux symbol, no characters from other games.")
    w("FORMAT: one square 1024x1024 PNG per icon, ONE single object centred with generous empty margin, fully transparent background (real alpha channel: no checkerboard, no white, no ground shadow). Absolutely no text, letters or numbers. It must read clearly at 32x32 pixels: one bold silhouette, few fine details.")
    w("Reply to each request with only the image.")
    w("```")
    w("")
    w("## BLOQUE DE NAVIDAD (pegar una vez al empezar el chat de Navidad)")
    w("")
    w("```")
    w("I will attach existing game icons one by one and ask for their Christmas version. Rules for every one: keep EXACTLY the same object, silhouette, pose, colours, outline thickness, size and position as the attached icon; only add the small decoration I name. The decoration must be at most a fifth of the icon, must not cover the symbol in the middle, and must use the same glossy toy style, thick navy outline (#1B2340) and top-left light. Square 1024x1024 PNG, fully transparent background, no text. Reply with only the image.")
    w("```")
    w("")
    w("Adornos (el prompt de cada icono dice cuál): " + "; ".join(f"**{k}** = {v}" for k, v in XMAS.items()) + ".")
    w("")
    sections = []
    for i in items:
        if i["section"] not in sections:
            sections.append(i["section"])
    titles = {"A": "A. Interfaz que ya existe: solo falta la versión de Navidad", "D": "D. Minerales, tesoros y premios: ya existen (no repetir)"}
    for sec in sections:
        group = [i for i in items if i["section"] == sec]
        w(f"## {titles.get(sec, sec)}")
        w("")
        if sec == "A":
            w("La versión normal ya está en el juego. Pide solo la de Navidad: adjunta el archivo de «Adjunta» y pega el prompt.")
            w("")
            w("| Archivo de Navidad | Qué es | Adjunta | Prompt (pegar tras el bloque de Navidad) |")
            w("|---|---|---|---|")
            for i in group:
                if i["xmas"]:
                    w(f"| `navidad/{i['file']}` | {i['what']} | `{i['source']}` | Christmas version of the attached icon; add {XMAS[i['xmas']]}. |")
                else:
                    w(f"| — | {i['what']} ({i['file']}) | — | {i['note']} |")
            w("")
            continue
        if sec == "D":
            w("Las 80 existen en `qa-clasica/assets/icons/minerales/Minerales1-5.png` (estilo pixel-arte) y se ven en el juego. Las rocas en 3D las está mejorando otro hilo. No hace falta versión de Navidad. Solo si quieres rehacerlas todas, avísame y preparo sus prompts.")
            w("")
            w(", ".join(i["file"] for i in group) + ".")
            w("")
            continue
        sheet_note = ""
        if sec.startswith("B"):
            sheet_note = " Las descripciones vienen de las hojas `0X_*.md` de esta carpeta; aquí van una a una."
        w(f"Prioridad: {', '.join(sorted({i['priority'] for i in group}))}.{sheet_note}")
        w("")
        w("| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |")
        w("|---|---|---|---|---|")
        for i in group:
            nav = f"sí: `navidad/{i['file']}`, {i['xmas']}" if i["xmas"] else "no"
            note = f" *{i['note']}*" if i["note"] else ""
            prompt = i["prompt"] if i["prompt"].startswith("Ver ") else f"Icon: {i['prompt'].rstrip('.')}."
            w(f"| `{i['file']}` | {i['what']}{note} | {i['size']} | {nav} | {prompt} |")
        w("")
        if any(i["xmas"] for i in group):
            w("Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.")
            w("")
    w("## Resumen por sección")
    w("")
    w("| Sección | Nuevas | De Navidad |")
    w("|---|---|---|")
    for sec in sections:
        group = [i for i in items if i["section"] == sec]
        w(f"| {titles.get(sec, sec)} | {len([i for i in group if not i['exists']])} | {len([i for i in group if i['xmas']])} |")
    w(f"| **Total** | **{len(todo)}** | **{len(xm)}** |")
    w("")
    return "\n".join(out)


def main():
    OUT_MD.write_text(md(), encoding="utf-8", newline="\n")
    OUT_JSON.write_text(json.dumps({"normal": ROOT_NORMAL, "navidad": ROOT_XMAS, "items": items}, ensure_ascii=False, indent=1),
                        encoding="utf-8", newline="\n")
    todo = [i for i in items if not i["exists"]]
    print(f"{len(items)} entradas: {len(todo)} nuevas, {len([i for i in items if i['xmas']])} de Navidad")


if __name__ == "__main__":
    main()
