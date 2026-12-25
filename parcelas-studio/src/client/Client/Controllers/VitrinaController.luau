-- La vitrina a la espalda (josemi, 25-12-2026): el hallazgo que luce cada jugador, en su urna y a la vista de todos.
-- Sale de tres atributos del jugador que pone ColeccionService (VitrinaPieza, VitrinaVariante y VitrinaPeana) y se
-- monta en cada cliente: por la red no viaja nada más. Se ven la tuya y las más cercanas, y dos veces por segundo se
-- mira cuáles tocan. Sin luces, sin partículas y sin nada por fotograma.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VitrinaModelo = require(ReplicatedStorage:WaitForChild("Shared").VitrinaModelo)
local HudLayout = require(script.Parent.HudLayout)

local VitrinaController = {}
local ESCALA = 0.42 -- 1,3 studs de ancho y 1,8 de alto
local CERCA = 70 -- studs
local VENTAJA = 12 -- studs de más para las que ya están puestas: en el borde no van y vienen
local TOPE, TOPE_TACTIL = 6, 4 -- urnas a la vez, con la tuya
local NUEVAS = 2 -- urnas que se montan como mucho en cada vuelta
local CADA = 0.5 -- segundos

local player = Players.LocalPlayer
local puestas: { [Player]: any } = {} -- { model, torso, clave }

-- Lo que hay que enseñar de un jugador, o nil si ahora no toca: sin pieza elegida, sin cuerpo, caído o montado en algo.
local function toca(p: Player)
	local id, character = p:GetAttribute("VitrinaPieza"), p.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not id or not humanoid or humanoid.Health <= 0 or humanoid.Sit or humanoid.PlatformStand then
		return nil
	end
	if character:GetAttribute("Riding") or character:GetAttribute("OnRails") or p:GetAttribute("MecaMontado") ~= nil or p:GetAttribute("ConMecha") then
		return nil
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not torso then
		return nil
	end
	local variante, peana = p:GetAttribute("VitrinaVariante"), p:GetAttribute("VitrinaPeana") or 1
	return { player = p, torso = torso, id = id, variante = variante, peana = peana, clave = string.format("%s|%s|%d", id, tostring(variante), peana) }
end

local function pon(info)
	local model = VitrinaModelo.urna(info.id, info.variante, info.peana, ESCALA)
	local puesta = { model = model, torso = info.torso, clave = info.clave }
	puestas[info.player] = puesta
	if not model then
		return -- pieza desconocida: apuntada para no volver a intentarlo cada medio segundo
	end
	model.Name = "Vitrina"
	local torso = info.torso
	local sitio = CFrame.new(0, -torso.Size.Y / 2, torso.Size.Z / 2 + 1.5 * ESCALA) -- la base, a la altura de la cintura
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local weld = Instance.new("Weld")
			weld.C0 = sitio * part.CFrame
			part.CFrame = torso.CFrame * weld.C0
			part.Massless, part.Anchored, part.CastShadow = true, false, false
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
			weld.Part0, weld.Part1 = torso, part
			weld.Parent = part
		end
	end
	model.Parent = torso.Parent -- dentro del personaje: se va con él y se esconde con él en primera persona
end

local function revisa()
	local mio = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local camara = workspace.CurrentCamera
	local centro = if mio then mio.Position elseif camara then camara.CFrame.Position else Vector3.zero
	local lista = {}
	for _, p in Players:GetPlayers() do
		local info = toca(p)
		if info then
			info.lejos = if p == player then -math.huge else (info.torso.Position - centro).Magnitude - (if puestas[p] then VENTAJA else 0)
			if info.lejos < CERCA then
				table.insert(lista, info)
			end
		end
	end
	table.sort(lista, function(a, b)
		return a.lejos < b.lejos
	end)
	local quedan = {}
	for i = 1, math.min(#lista, if HudLayout.profile().touch then TOPE_TACTIL else TOPE) do
		quedan[lista[i].player] = lista[i]
	end
	for p, puesta in puestas do
		local info = quedan[p]
		if not info or info.clave ~= puesta.clave or info.torso ~= puesta.torso then
			if puesta.model then
				puesta.model:Destroy()
			end
			puestas[p] = nil
		end
	end
	local nuevas = 0
	for _, info in lista do
		if quedan[info.player] and not puestas[info.player] and nuevas < NUEVAS then
			nuevas += 1
			pon(info)
		end
	end
end

function VitrinaController.start()
	task.spawn(function()
		local dicho = nil
		while true do
			local ok, err = pcall(revisa)
			if not ok and err ~= dicho then
				dicho = err
				warn("[Vitrina] " .. tostring(err))
			end
			task.wait(CADA)
		end
	end)
end

return VitrinaController
