-- Raíces de la Megaveta: mientras dura el suceso, alguna roca normal de cada mina con gente queda marcada.
-- Se pica, se rompe y da lo mismo que siempre; romperla cuenta además como ayuda (MegavetaService).
--   * Una por jugador que tenga esa zona abierta y esté dentro, como mucho M.RAICES por mina.
--   * Solo rocas enteras y normales: ni vetas, ni heladas, ni sueltas, ni de otro, ni de la suerte.
--   * No crea rocas ni cambia su vida: son las de la capa, con una marca. Al acabar se quitan todas.
-- La marca es el atributo Raiz y la etiqueta RaizMegaveta. El dibujo lo pone el cliente (EventoController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared.Config.Enganche).MEGAVETA
local Formulas = require(Shared.Formulas)
local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)

local EventoRaices = {}
local marcas = {} -- [roca] = zona
local espera = {} -- [jugador] = os.clock() hasta el que no le brota otra
local PASOS = 16 -- studs que se andan en un segundo
local GOLPES = 4 -- por segundo, del taladro más lento
local ESPECIAL = { "Vein", "Temp", "OwnerId", "Lucky", "Ice", "Megaveta", "Raiz" }

local function quita(rock)
	marcas[rock] = nil
	rock:SetAttribute("Raiz", nil)
	rock:RemoveTag("RaizMegaveta")
end

local function sirve(rock)
	if not rock:HasTag("Rock") or rock:GetAttribute("HP") ~= rock:GetAttribute("MaxHP") then
		return false -- ya la está picando alguien
	end
	for _, name in ESPECIAL do
		local value = rock:GetAttribute(name)
		if value ~= nil and value ~= false and value ~= 0 then
			return false
		end
	end
	return true
end

-- Marca la que antes puede romper ese jugador, contando lo que tarda en llegar y lo dura que es: con el
-- primer taladro sale una común, no la legendaria que tenga al lado.
local function brota(zona, quien)
	local folder = MapService.fields[zona]:FindFirstChild("Rocks")
	local best, bestTime = nil, math.huge
	for _, rock in folder and folder:GetChildren() or {} do
		if rock:IsA("BasePart") and sirve(rock) then
			local seconds = (rock.Position - quien.sitio).Magnitude / PASOS + rock:GetAttribute("HP") / (quien.potencia * GOLPES)
			if seconds < bestTime then
				best, bestTime = rock, seconds
			end
		end
	end
	if best then
		marcas[best] = zona
		best:SetAttribute("Raiz", true)
		best:AddTag("RaizMegaveta")
	end
	return best ~= nil
end

-- Una vez por segundo mientras dura el suceso.
function EventoRaices.revisa()
	local hay, gente, now = {}, {}, os.clock()
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		local root = data and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local zona = root and (MapService.fieldAt(root.Position) or MapService.parcelAt(root.Position)) -- la capa más honda, por el cuadrado
		if zona and MapService.fields[zona] and Formulas.fieldUnlocked(data, zona) then
			gente[zona] = gente[zona] or {}
			if (espera[player] or 0) <= now then
				table.insert(gente[zona], { sitio = root.Position, potencia = Formulas.power(data) })
			end
		end
	end
	for rock, zona in marcas do
		if not rock.Parent or not rock:HasTag("Rock") or not gente[zona] then
			quita(rock) -- rota, o ya no queda nadie en esa mina
		else
			hay[zona] = (hay[zona] or 0) + 1
		end
	end
	for zona, lista in gente do
		for i = (hay[zona] or 0) + 1, math.min(#lista, M.RAICES) do
			if not brota(zona, lista[i]) then
				break
			end
		end
	end
end

-- ¿La roca que acaba de romper este jugador era una raíz? Le deja un respiro antes de la siguiente.
function EventoRaices.rota(rock, player)
	if not rock:GetAttribute("Raiz") then
		return false
	end
	quita(rock)
	espera[player] = os.clock() + M.RAIZ_ESPERA
	return true
end

function EventoRaices.acaba()
	for rock in table.clone(marcas) do
		quita(rock)
	end
	table.clear(espera)
end

return EventoRaices
