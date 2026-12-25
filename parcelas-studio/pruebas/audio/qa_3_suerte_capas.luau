-- Bloque de la Suerte, caída de capa y Megaveta.
if not INSTALADOS then
	return
end
local function bloque(W, mio)
	local carpeta = W.workspace:FindFirstChild("BloquesSuerte")
	if not carpeta then
		carpeta = Instance.new("Folder", W.workspace)
		carpeta.Name = "BloquesSuerte"
	end
	return H.roca(W, { id = "Piedra", hp = 20, padre = carpeta, atributos = { Lucky = true, OwnerId = if mio then 77 else 5 } })
end

H.case("aparece, llama, sube con cada golpe, canta en las grietas y estalla", function()
	local W = H.cliente()
	local carpeta = Instance.new("Folder", W.workspace)
	carpeta.Name = "BloquesSuerte"
	W.control("SonidoEventos").start()
	task.wait(0.1)
	local roca = bloque(W, true)
	task.wait(1)
	igual(#H.oido(0, "^suerte_aparece"), 1, "aparece")
	igual(#H.oido(0, "^suerte_llama"), 1, "llama")
	-- El acorde de SuerteController con «streak» queda dentro
	cierto(not W.sonido.play("streak", roca.Position, 1.2, 0.7), "el acorde antiguo suena encima")
	cierto(W.sonido.play("streak", nil, 1.2, 0.7), "la nota de la racha se ha perdido")
	local tonos = {}
	for i = 1, 12 do
		roca:SetAttribute("HP", 20 * (1 - i / 12))
		W.sonido.hit(roca)
		if i % 4 == 0 and i < 12 then
			W.sonido.stage("stone", i / 4, roca.Position)
		end
		task.wait(0.2)
	end
	for _, x in H.oido(0, "^suerte_golpe") do
		table.insert(tonos, x.tono)
	end
	igual(#tonos, 12, "golpes")
	cierto(tonos[12] > tonos[1] * 1.15, "no sube")
	igual(#H.oido(0, "^suerte_grieta_1") + #H.oido(0, "^suerte_grieta_2"), 2, "grietas")
	igual(#H.oido(0, "^golpe_stone"), 0, "suena a piedra")
	local llama = H.oido(0, "^suerte_llama")[1].sound
	W.sonido.rockBroken(roca.Position, Color3.new(1, 1, 1))
	roca:Destroy()
	task.wait(0.6)
	igual(#H.oido(0, "^suerte_estallido"), 1, "estallido")
	igual(#H.oido(0, "^rotura_stone"), 0, "rotura de piedra encima")
	cierto(not llama.IsPlaying, "sigue llamando")
end)

H.case("el bloque de otro se oye bajo y si se quita entero no estalla", function()
	local W = H.cliente()
	local carpeta = Instance.new("Folder", W.workspace)
	carpeta.Name = "BloquesSuerte"
	W.control("SonidoEventos").start()
	task.wait(0.1)
	local ajeno = bloque(W, false)
	task.wait(0.5)
	cierto(H.oido(0, "^suerte_aparece")[1].vol < 0.4 * 0.45, "demasiado fuerte")
	ajeno:Destroy()
	task.wait(1)
	igual(#H.oido(0, "^suerte_estallido"), 0, "estalla sin romperse")
end)

H.case("la melodía de lo que toca entra tras el estallido", function()
	local W = H.cliente()
	local Firmas = W.require("shared/Firmas")
	local nombre = Firmas.forLucky and Firmas.forLucky("Oro") or nil
	if nombre then
		local primera = math.huge
		for _, n in Firmas.scores[nombre].notes do
			primera = math.min(primera, n.at)
		end
		cierto(primera >= 0.6, "empieza a los " .. primera)
	end
end)

H.case("caída de capa: cruje, cede, caes y la nueva se presenta, sin el aviso antiguo", function()
	local W = H.cliente({ posicion = Vector3.new(0, 4, 0) })
	local Capas = W.require("shared/CapaEventos")
	W.control("SonidoEventos").start()
	task.wait(0.1)
	for _, nombre in { "capa_agotada", "suelo_roto", "capa_llegada" } do
		cierto(Capas.atendido("sonido", nombre), "sin atender: " .. nombre)
	end
	local info = { parcela = "Pradera", nivel = 1, destino = 2, centro = Vector3.new(0, 0, 0), medio = Vector3.new(50, 1, 50), suelo = 0, caida = 12, dentro = true, mio = true }
	Capas.lanzar("capa_agotada", info)
	cierto(not W.sonido.play("planta_down"), "el aviso antiguo suena encima")
	task.wait(1.6)
	Capas.lanzar("suelo_roto", info)
	task.wait(0.5)
	info.nivel = 2
	Capas.lanzar("capa_llegada", info)
	task.wait(3)
	Capas.lanzar("capa_lista", info)
	task.wait(2)
	Capas.lanzar("capa_fondo", info)
	task.wait(3)
	Capas.lanzar("capa_reinicio", info)
	task.wait(1)
	local orden = {}
	for _, x in H.oido(0, "^capa_") do
		table.insert(orden, x.nombre)
	end
	igual(table.concat(orden, " "), "capa_agotada capa_tiembla capa_quiebra capa_caida capa_llega_2 capa_lista capa_fondo capa_sube", "orden")
end)

H.case("la caída de otra mina se oye lejos y sin tu caída", function()
	local W = H.cliente({ posicion = Vector3.new(0, 4, 0) })
	local Capas = W.require("shared/CapaEventos")
	W.control("SonidoEventos").start()
	task.wait(0.1)
	Capas.lanzar("suelo_roto", { nivel = 1, destino = 2, centro = Vector3.new(90, 0, 0), dentro = false, mio = false })
	task.wait(1)
	igual(#H.oido(0, "^capa_quiebra"), 1, "quiebra")
	cierto(H.oido(0, "^capa_quiebra")[1].vol < 0.62 * 0.6, "demasiado fuerte")
	cierto(H.oido(0, "^capa_quiebra")[1].donde, "sin sitio")
	igual(#H.oido(0, "^capa_caida"), 0, "cae quien no está")
end)

H.case("cada capa se presenta con la suya", function()
	local W = H.cliente()
	local Capas = W.require("shared/CapaEventos")
	W.control("SonidoEventos").start()
	task.wait(0.1)
	for n = 1, 6 do
		Capas.lanzar("capa_llegada", { nivel = n, dentro = true, mio = true })
		task.wait(3)
		igual(#H.oido(0, "^capa_llega_" .. n), 1, "capa " .. n)
	end
end)
