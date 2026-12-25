-- LLEGADAS A UNA ZONA (josemi, puntos 10, 13 y 14): sitio con la vista limpia, nunca encima de una roca ni de otro
-- jugador, y nunca debajo del letrero de la puerta. La geometría de verdad se mide en Studio con mapa/probar-llegadas.luau.
local V3 = H.Vector3
local w = H.server({})
w.STUBS["server/Services/TravelService"] = nil -- el de verdad
local Travel = w.require("server/Services/TravelService")
local field = { center = V3.new(160, 10, -180), entry = "W" }
local spots = { V3.new(103, 13, -154), V3.new(103, 13, -148), V3.new(103, 13, -142) }
local cfs = {}
for i, s in spots do cfs[i] = w.G.CFrame.lookAt(s, V3.new(field.center.X, s.Y, field.center.Z)) end
local floor = function() return 10 end
local function free(taken: { [number]: string })
	return function(at, crowd)
		for i, s in spots do
			if (at - s).Magnitude < 1 and taken[i] then return crowd and taken[i] == "gente" or false end
		end
		return true
	end
end
H.case("sin nadie, al mejor sitio y mirando al centro", function()
	local goal = Travel.zoneArrival(field, free({}), floor, cfs)
	H.eq(goal.Position, spots[1])
	H.truthy(goal.LookVector:Dot((field.center - spots[1]) * V3.new(1, 0, 1)) > 0, "mira hacia dentro: " .. tostring(goal.LookVector))
end)
H.case("con gente, al siguiente", function()
	H.eq(Travel.zoneArrival(field, free({ "gente" }), floor, cfs).Position, spots[2])
	H.eq(Travel.zoneArrival(field, free({ "gente", "gente" }), floor, cfs).Position, spots[3])
end)
H.case("con todos ocupados por gente, al primero: nunca al eje de la puerta", function()
	H.eq(Travel.zoneArrival(field, free({ "gente", "gente", "gente" }), floor, cfs).Position, spots[1])
	H.eq(Travel.zoneArrival(field, free({ "roca", "gente", "gente" }), floor, cfs).Position, spots[2], "ni a una roca")
end)
H.case("un suelo a otra altura (roca, pozo) no vale", function()
	local goal = Travel.zoneArrival(field, free({}), function(at) return if at.Z < -150 then -30 else 10 end, cfs)
	H.eq(goal.Position, spots[2])
end)
H.case("sin sitios apuntados sigue llegando como antes", function()
	local goal = Travel.zoneArrival(field, function() return true end, floor, {})
	H.near(goal.Position.Z, -180, 0.01)
end)

-- La puerta cerrada (josemi, punto 16): tocarla por fuera no es entrar, y sin elegir mina nunca se manda a una cerrada.
do
	local Fields, Zonas = w.require("shared/Config/Fields"), w.require("shared/Zonas")
	Travel.makeTests = function() return function() return true end, function() return 10 end end -- suelo llano y libre
	local function start() Travel.start(w.GS, w.DS, {
		fields = {}, arrivals = {}, shops = {}, sellPoints = {}, sellers = {},
		fieldAt = Zonas.at,
		arrivalSpots = function(id)
			return { w.G.CFrame.new(Fields[id].center + V3.new(if Fields[id].entry == "W" then -57 else 57, 3, 26)) }
		end,
	}) end
	local function at(id, u) -- u = studs desde el centro hacia la puerta
		return Fields[id].center + V3.new(if Fields[id].entry == "W" then -u else u, 3, -10)
	end
	H.case("tocar por fuera una puerta cerrada no cuenta como estar dentro, en las once", function()
		for id = 2, 12 do
			H.eq(Zonas.at(at(id, 69.5)), nil, "por fuera de la " .. id)
			H.eq(Zonas.at(at(id, 66)), id, "por dentro de la " .. id)
		end
	end)
	H.case("UltimaMina solo guarda minas abiertas, y arregla una cerrada que ya estuviera", function()
		start()
		local player, data = w.join({ position = at(1, 50) })
		data.zones = 1
		H.run(2.5)
		H.eq(player:GetAttribute("UltimaMina"), 1)
		w.moveTo(player, at(2, 50))
		H.run(2.5)
		H.eq(player:GetAttribute("UltimaMina"), 1, "dentro de una cerrada, por lo que sea")
		player:SetAttribute("UltimaMina", 7)
		H.run(2.5)
		H.eq(player:GetAttribute("UltimaMina"), 1, "una vieja que ya no vale")
	end)
	H.case("IR A PICAR sin elegir mina va a la mejor abierta; elegida a propósito, una cerrada se niega", function()
		start()
		local player, data = w.join({ position = V3.new(0, 3, 60) })
		data.zones = 1
		player:SetAttribute("UltimaMina", 2)
		player.Character.HumanoidRootPart.Anchored = false
		local ok, text = Travel.request(player, "Mine", nil)
		H.eq(ok, true, "viaja: " .. tostring(text))
		H.eq(Zonas.at(player.Character.HumanoidRootPart.Position), 1, "a la Pradera")
		H.run(5)
		w.moveTo(player, V3.new(0, 3, 60))
		local yes, why = Travel.request(player, "Mine", 2)
		H.eq(yes, false)
		H.truthy(type(why) == "string" and #why > 5, "y dice por qué")
	end)
end

H.finish("Llegadas a una zona")
