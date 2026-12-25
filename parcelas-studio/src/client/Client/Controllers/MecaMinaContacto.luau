-- CONTACTO DE LA BROCA: hacia dónde apunta el antebrazo del meca y cuánto sale el pistón para que la punta toque
-- la roca de verdad. Son cuentas puras: ni crean nada ni miran la partida. Las usan MecaMinaCuerpo (que mueve
-- los motores), MecaMinaController (que decide si se llega) y pruebas/qa_mecas_montado.js.
--
-- El eje de la broca pasa justo por el codo (MecaModelos), así que basta con girar el antebrazo desde el codo
-- hasta que ese eje cruza el punto y sacar la broca lo que falte. Antes de eso ayudan la cintura, que adelanta el
-- hombro, y el hombro, que lleva el codo hacia delante o hacia atrás.
local Contacto = {}

Contacto.YAW = math.rad(50) -- tope del antebrazo hacia los lados, respecto al torso
Contacto.PITCH = math.rad(55) -- y hacia arriba o abajo
Contacto.CINTURA = math.rad(35) -- lo que ayuda la cintura como mucho
Contacto.HOMBRO = 0.9 -- radianes que el brazo se adelanta o se recoge
Contacto.HUNDE = 0.4 -- studs que entra la punta en la roca en el golpe
Contacto.VUELVE = 1.1 -- studs que retrocede entre golpe y golpe
Contacto.RECOGE = 1 -- studs que la broca se mete en el guantelete si la roca está pegada

export type Medidas = {
	cintura: CFrame, -- unión de la cintura en el espacio de la base (reposo)
	torso: CFrame, -- del marco de la cintura al del hombro, en reposo
	brazo: CFrame, -- del marco del hombro al del codo, en reposo
	base: number, -- del codo a la base de la broca
	largo: number, -- de la broca
	piston: number, -- lo que puede salir
}
export type Apunte = {
	yaw: number, pitch: number, -- giro del antebrazo respecto al torso
	salida: number, -- del pistón
	punta: Vector3, -- dónde queda la punta
	falta: number, -- studs que no llega (0 = llega)
	fuera: number, -- radianes que se sale de los topes (0 = dentro)
}

-- codo: marco del codo mirando a -Z hacia delante (sin contar el giro del antebrazo).
-- hunde: cuánto entra la punta más allá del punto (negativo = se queda corta, al retroceder).
function Contacto.resolver(codo: CFrame, base: number, largo: number, piston: number, punto: Vector3, hunde: number?): Apunte
	local v = codo:PointToObjectSpace(punto)
	local llano = math.sqrt(v.X * v.X + v.Z * v.Z)
	local quiereYaw = if llano > 1e-4 then math.atan2(-v.X, -v.Z) else 0
	local quierePitch = math.atan2(v.Y, llano)
	local yaw = math.clamp(quiereYaw, -Contacto.YAW, Contacto.YAW)
	local pitch = math.clamp(quierePitch, -Contacto.PITCH, Contacto.PITCH)
	local quiere = v.Magnitude + (hunde or 0) - (base + largo)
	local salida = math.clamp(quiere, -Contacto.RECOGE, piston)
	local eje = CFrame.fromOrientation(pitch, yaw, 0)
	return {
		yaw = yaw,
		pitch = pitch,
		salida = salida,
		punta = (codo * eje * CFrame.new(0, 0, -(base + largo + salida))).Position,
		falta = math.max(quiere - piston, 0),
		fuera = math.max(math.abs(quiereYaw - yaw), math.abs(quierePitch - pitch)),
	}
end

-- Giro del antebrazo para el motor del codo, descontando lo que ya ha girado el hombro.
function Contacto.giroCodo(hombro: number, yaw: number, pitch: number): CFrame
	return CFrame.Angles(-hombro, 0, 0) * CFrame.fromOrientation(pitch, yaw, 0)
end

-- Marco del codo con la cintura y el hombro ya colocados, mirando como el torso.
function Contacto.marcoCodo(torso: CFrame, m: Medidas, hombro: number): CFrame
	local union = torso * m.torso
	return union.Rotation + (union * CFrame.Angles(hombro, 0, 0) * m.brazo).Position
end

-- Cuánto ayudan la cintura (giro e inclinación) y el hombro para llegar a un punto. base: CFrame de la base del meca.
function Contacto.ayuda(base: CFrame, m: Medidas, punto: Vector3): (number, number, number)
	local codo = Contacto.marcoCodo(base * m.cintura, m, 0)
	local v = codo:PointToObjectSpace(punto)
	local llano = math.sqrt(v.X * v.X + v.Z * v.Z)
	local yaw = if llano > 1e-4 then math.atan2(-v.X, -v.Z) else 0
	local giro = math.clamp(yaw * 0.55, -Contacto.CINTURA, Contacto.CINTURA)
	local inclina = math.clamp(math.atan2(v.Y, llano) * 0.22, -0.24, 0.12)
	local torso = base * m.cintura * CFrame.Angles(inclina, giro, 0)
	local lejos = (Contacto.marcoCodo(torso, m, 0):PointToObjectSpace(punto)).Magnitude
	-- Con el pistón a medio salir queda recorrido para empujar y para retroceder.
	local sobra = lejos - (m.base + m.largo) - m.piston * 0.45
	local palanca = math.max(m.brazo.Position.Magnitude, 0.1)
	return giro, inclina, math.clamp(sobra / palanca, -Contacto.HOMBRO, Contacto.HOMBRO)
end

-- El plan entero de una vez: lo que haría el meca parado donde está.
function Contacto.plan(base: CFrame, m: Medidas, punto: Vector3, hunde: number?): Apunte
	local giro, inclina, hombro = Contacto.ayuda(base, m, punto)
	local torso = base * m.cintura * CFrame.Angles(inclina, giro, 0)
	return Contacto.resolver(Contacto.marcoCodo(torso, m, hombro), m.base, m.largo, m.piston, punto, hunde or Contacto.HUNDE)
end

-- Vaivén de la broca. fase: 0 en un golpe, 1 en el siguiente. En el golpe la punta entra HUNDE y a mitad de camino
-- ha retrocedido VUELVE: empuja y retrocede sin saltos.
function Contacto.vaiven(fase: number): number
	return Contacto.HUNDE - Contacto.VUELVE * math.sin(math.pi * math.clamp(fase, 0, 1))
end

-- Reloj de golpes: cuándo toca el siguiente. Acumula el tiempo exacto para que el ritmo no dependa de los fotogramas
-- y, si se ha parado un rato, no regala golpes atrasados.
function Contacto.siguiente(previsto: number, ahora: number, ritmo: number): number
	local paso = 1 / ritmo
	return if ahora - previsto > paso then ahora + paso else previsto + paso
end

return Contacto
