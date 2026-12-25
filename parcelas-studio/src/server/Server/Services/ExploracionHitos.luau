-- Pone en el mapa los doce hitos de la exploración, el mojón que marca el desvío de cada uno, junto a la avenida, y
-- la torre de los miradores que el mapa no traiga ya (piezas HitoExploracion con Tipo = "mirador").
-- Recetas en Shared/ExploracionPiezas y sitios en Config/Exploracion: aquí solo se busca el suelo y se montan.
-- Se puede llamar en Edición para dejarlos guardados en el lugar; si ya están, no hace nada.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Exploracion = require(Shared.Config.Exploracion)
local Fields = require(Shared.Config.Fields)
local Piezas = require(Shared.ExploracionPiezas)

local ExploracionHitos = {}

-- Altura del suelo en ese punto: primero cerca de la altura prevista (para no chocar con un techo) y luego desde
-- más arriba. nil si no hay nada debajo.
function ExploracionHitos.suelo(map: Instance, pos: Vector3): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	params.RespectCanCollide = true
	for _, sube in { 5, 24 } do
		local hit = workspace:Raycast(pos + Vector3.new(0, sube, 0), Vector3.new(0, -sube - 24, 0), params)
		if hit then
			return hit.Position.Y
		end
	end
	return nil
end

function ExploracionHitos.construir(map: Instance): Instance
	local ya = map:FindFirstChild("Exploracion")
	if ya then
		return ya
	end
	local root = Instance.new("Model")
	root.Name = "Exploracion"
	local function pon(nombre: string, list: { any }, pos: Vector3, mira: Vector3, etiqueta: string, bioma: number)
		pos = Vector3.new(pos.X, ExploracionHitos.suelo(map, pos) or pos.Y, pos.Z)
		local model = Piezas.monta(nombre, list, CFrame.lookAt(pos, Vector3.new(mira.X, pos.Y, mira.Z)))
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- llega entero o no llega
		Piezas.etiqueta(model, bioma, etiqueta)
		model.Parent = root
	end
	local hechos = {}
	for _, pieza in CollectionService:GetTagged("HitoExploracion") do
		if pieza:GetAttribute("Tipo") == "mirador" and pieza:IsDescendantOf(workspace) then
			hechos[pieza:GetAttribute("Bioma")] = true
		end
	end
	for bioma = 1, 12 do
		if not hechos[bioma] then
			local torre = Exploracion.sitio(bioma, "mirador")
			local pie = torre.ruta[1]
			local pos = Vector3.new(torre.pos.X, (ExploracionHitos.suelo(map, pie) or pie.Y) + 9, torre.pos.Z)
			local fuera = if Fields[bioma].entry == "E" then 1 else -1 -- mira a la avenida; su +X es entonces +Z o -Z
			local model = Piezas.monta("Mirador_" .. bioma, Piezas.mirador(bioma, torre.lado * fuera), CFrame.lookAt(pos, pos + Vector3.new(fuera, 0, 0)))
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			model.Parent = root
		end
		local sitio = Exploracion.sitio(bioma, "hito")
		pon("Hito_" .. bioma, Piezas.hito(bioma), sitio.pos, sitio.ruta[#sitio.ruta], Piezas.HITO, bioma)
		pon("Mojon_" .. bioma, Piezas.mojon(bioma), sitio.mojon, Vector3.new(0, 0, sitio.mojon.Z), Piezas.MOJON, bioma)
	end
	root.Parent = map -- al final, para que el suelo se busque sin tropezar con lo recién puesto
	return root
end

return ExploracionHitos
