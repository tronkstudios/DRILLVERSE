-- 6. LOS CARTELES DE LAS PUERTAS dicen lo que pide cada mina: capas de la anterior y taladro (Config/Regiones).
-- Se puede repetir.
local copia = game.ReplicatedStorage.Shared:Clone()
copia.Parent = game.ReplicatedStorage
local ok, texto = pcall(function()
	local Fields, Regiones = require(copia.Config.Fields), require(copia.Config.Regiones)
	local lineas = {}
	for id, field in Fields do
		local mina = workspace.Map:FindFirstChild(field.name)
		for _, d in id > 1 and mina and mina:GetDescendants() or {} do
			if d.Name == "PlacaRequisito" and d:FindFirstChild("Sign") then
				for _, t in d.Sign:GetDescendants() do
					if t:IsA("TextLabel") then t.Text = Regiones.cartel(id) end
				end
				table.insert(lineas, id .. " " .. Regiones.cartel(id))
			end
		end
	end
	return table.concat(lineas, " | ")
end)
copia:Destroy()
return texto
