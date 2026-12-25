-- Combate en pausa (josemi, 25-12: «pausamos los enemigos temporalmente y mantenemos su código recuperable»).
-- Con Config/Combate.ON = false no nace nadie, no tiembla nada y nadie pega; con true, todo como antes.
local V = H.Vector3

local function setup(on)
	local w = H.world({})
	w.STUBS["shared/Config/Combate"] = { ON = on }
	return w
end

H.case("en pausa por defecto, y se recupera con una sola línea", function()
	H.eq(H.world({}).require("shared/Config/Combate").ON, false, "el ajuste está en pausa")
end)

H.case("las lecciones de La Estirpe no piden derrotar a nadie en pausa y vuelven solas", function()
	local paused, normal = setup(false).require("shared/Config/Legacy"), setup(true).require("shared/Config/Legacy")
	H.eq(#paused.LESSONS, #normal.LESSONS, "mismo número de lecciones: los pasos guardados siguen valiendo")
	for i, lesson in paused.LESSONS do
		H.truthy(lesson.kind ~= "enemies" and lesson.kind ~= "boss", "la lección " .. i .. " se puede hacer sin enemigos")
		H.truthy(string.format(lesson.text, lesson.goal(0)) ~= "", "el texto de la lección " .. i .. " admite su cifra")
	end
	H.eq(normal.LESSONS[4].kind, "enemies", "con el combate encendido, la de siempre")
	H.eq(normal.LESSONS[6].kind, "boss", "y la del jefe")
end)

H.case("la ayuda habla de explorar y no de luchar", function()
	local paused, normal = setup(false).require("shared/Config/Ayuda"), setup(true).require("shared/Config/Ayuda")
	for _, page in paused.PAGINAS do
		for _, card in page.tarjetas do
			H.truthy(card.id ~= "luchar", "sin tarjeta de lucha en " .. page.nombre)
		end
		H.eq(#page.tarjetas, 4, "cuatro tarjetas en " .. page.nombre)
	end
	H.eq(normal.PAGINAS[2].tarjetas[1].id, "luchar", "vuelve con el combate")
end)

H.case("el servidor no saca enemigos, jefes ni temblores en pausa", function()
	local w = setup(false)
	local ok, combat = pcall(w.require, "server/Services/CombatService")
	H.truthy(ok, "CombatService se carga: " .. tostring(combat))
	H.eq(combat.spawnEnemyAt(V.new(0, 0, 0)), nil, "no nace ningún enemigo suelto")
	H.eq(combat.spawnEnemy(1), nil, "ni en una mina")
	H.eq(combat.spawnBoss(4), nil, "ni un jefe")
	H.eq(combat.triggerQuake(1), 0, "ni sale nadie en un temblor")
	combat.addTremor(1, 100)
	H.eq(combat.enemyCount(), 0, "picar no despierta a nadie")
end)

H.finish("Combate en pausa")
