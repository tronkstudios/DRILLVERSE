-- Las animaciones de combate, con los dos tipos de articulación de R15, y que al parar no quede nada.
local Poses = CARGA("client/Combat/Poses")
local seen = {}
for _, kind in { "Motor6D", "AnimationConstraint" } do
	local before = CONEXIONES
	local character = PERSONAJE(kind)
	local shoulder = character.RightUpperArm.RightShoulder
	ES(kind .. ": arranca una vez", Poses.start() == true and Poses.start() == false)
	Poses.play(character, "Thrust")
	CORRE(0.148)
	local moved = shoulder.Transform
	ES(kind .. ": el golpe mueve el brazo", not moved:FuzzyEq(CFrame.identity, 0.05))
	seen[kind] = moved
	-- Parón: clavado mientras dura.
	Poses.pausa(character, 0.1)
	CORRE(0.05)
	local held = shoulder.Transform
	CORRE(0.03)
	ES(kind .. ": el parón lo clava", held:FuzzyEq(shoulder.Transform, 0.06))
	Poses.hold(character, "Block", true)
	CORRE(0.3)
	Poses.stop()
	ES(kind .. ": al parar vuelve como estaba", shoulder.Transform:FuzzyEq(CFrame.identity, 1e-6))
	ES(kind .. ": sin conexiones sueltas", CONEXIONES == before, CONEXIONES - before)
end
ES("los dos tipos se mueven igual", seen.Motor6D:FuzzyEq(seen.AnimationConstraint, 1e-6))
RESUMEN()
