-- Combate de práctica (pruebas internas). Con PRACTICA en false no se carga nada suyo.
if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Combate).PRACTICA then
	task.spawn(function()
		local ok, err = pcall(function()
			require(Controllers:WaitForChild("PracticaController")).start()
		end)
		if not ok then
			warn("[PracticaController]", err)
		end
	end)
end
