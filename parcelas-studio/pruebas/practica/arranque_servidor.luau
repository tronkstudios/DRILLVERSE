-- Habilidades de la sala de práctica: comprar con monedas del juego y equipar. Con PRACTICA en false no se carga.
if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Combate).PRACTICA then
	local habilidadesOk, habilidadesError = pcall(function()
		require(Services.PracticaHabilidadesService).start(GameService, DataService)
	end)
	if not habilidadesOk then
		warn("[Drillverse] PracticaHabilidadesService no ha arrancado:", habilidadesError)
	end
end
