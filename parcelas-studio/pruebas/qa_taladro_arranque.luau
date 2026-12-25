-- EL TALADRO AL ARRANCAR EL SERVIDOR (Minerales, entrega 9): la broca se talla en el servidor y tarda un poco. Mientras
-- tanto nadie se queda sin taladro, ni con dos, ni aunque reaparezca o compre otro en medio.
local w = H.server({ extraStubs = { ["shared/Models"] = {
	drillTool = function(def)
		local tool = Instance.new("Tool")
		tool.Name = def.name
		tool:SetAttribute("DrillId", def.id)
		return tool
	end,
	applySkin = function() end,
} } })
local V = H.Vector3
local function mesa()
	local player, data = w.join({ position = V.new(0, 3, 0) })
	H.run(6) -- lo que da el propio juego al entrar
	local function taladros()
		local list = {}
		for _, container in { player:FindFirstChild("Backpack"), player.Character } do
			for _, item in container and container:GetChildren() or {} do
				if item:IsA("Tool") and item:GetAttribute("DrillId") then table.insert(list, item) end
			end
		end
		return list
	end
	return player, data, taladros
end
local RS = w.game:GetService("ReplicatedStorage")
rawset(RS, "WaitForChild", function(self, name, limit) -- el del banco no espera; el de Roblox sí
	local waited = 0
	while not self:FindFirstChild(name) and waited < (limit or 60) do
		waited += H.task.wait(0.2)
	end
	return self:FindFirstChild(name)
end)
local function brocas(on)
	local f = RS:FindFirstChild("BrocasTalladas")
	if on and not f then f = Instance.new("Folder") f.Name = "BrocasTalladas" f.Parent = RS elseif not on and f then f:Destroy() end
end

H.case("sin la broca tallada da un taladro al momento, y lo cambia por otro igual cuando está", function()
	brocas(false)
	local player, data, taladros = mesa()
	w.GS.giveDrill(player)
	local list = taladros()
	H.eq(#list, 1, "taladro en el mismo instante")
	H.run(8)
	H.eq(taladros()[1], list[1], "sigue con el mismo mientras no está la broca")
	brocas(true)
	H.run(1)
	H.eq(#taladros(), 1, "uno solo")
	H.truthy(taladros()[1] ~= list[1], "es el nuevo")
	H.eq(taladros()[1]:GetAttribute("DrillId"), data.drill)
	local bueno = taladros()[1]
	H.run(40)
	H.eq(taladros()[1], bueno, "y ya no se cambia más")
end)

H.case("comprar otro o reaparecer en medio deja uno, el último", function()
	brocas(false)
	local player, data, taladros = mesa()
	w.GS.giveDrill(player)
	data.drill = 2
	w.GS.giveDrill(player)
	H.eq(#taladros(), 1)
	H.eq(taladros()[1]:GetAttribute("DrillId"), 2, "el comprado, sin esperar")
	for _, t in taladros() do t:Destroy() end -- lo que pasa al morir
	w.GS.giveDrill(player)
	H.eq(#taladros(), 1, "al reaparecer")
	brocas(true)
	H.run(1)
	H.eq(#taladros(), 1, "tras el cambio")
	H.eq(taladros()[1]:GetAttribute("DrillId"), 2)
end)

H.case("con la broca lista no hay ningún cambio", function()
	brocas(true)
	local player, _, taladros = mesa()
	w.GS.giveDrill(player)
	local uno = taladros()[1]
	H.run(40)
	H.eq(taladros()[1], uno)
end)

H.finish("El taladro al arrancar el servidor")
