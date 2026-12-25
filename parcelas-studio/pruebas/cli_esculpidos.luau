-- Minerales esculpidos: se comparten entre rocas, se hacen de uno en uno, cambian con el desgaste, saltan en trozos y,
-- si el dispositivo no puede con las mallas, vuelve el aspecto de antes. AssetService es de mentira y lleva la cuenta.
local V = Vector3.new
local nothing = function() end
local function world(opts)
	opts = opts or {}
	local W = H.client({ position = V(0, 3, 0) })
	local count = { alive = 0, most = 0, made = 0 }
	W.count = count
	local assets = W.service("AssetService")
	function assets:CreateEditableMesh()
		if opts.broken then return nil end
		count.alive += 1
		count.most = math.max(count.most, count.alive)
		local n = 0
		local function id() n += 1 return n end
		local mesh = { faces = 0 }
		mesh.AddVertex, mesh.AddUV, mesh.AddColor, mesh.AddNormal = id, id, id, id
		function mesh:AddTriangle() self.faces += 1 return id() end
		mesh.SetFaceNormals, mesh.SetFaceColors, mesh.SetFaceUVs = nothing, nothing, nothing
		function mesh:Destroy() count.alive -= 1 end
		return mesh
	end
	W.STUBS["shared/Fijo"] = { contenido = function(mesh) return if opts.blocked then nil else mesh end }
	function assets:CreateMeshPartAsync(mesh)
		count.made += 1
		H.truthy(mesh.faces > 0 and mesh.faces < 20000, "caras " .. mesh.faces)
		return Instance.new("MeshPart")
	end
	W.STUBS["client/Controllers/Effects"] = { stage = nothing }
	W.STUBS["shared/Facetario"] = { estado = function() return "sólido" end, tipo = nothing, plantilla = nothing, track = nothing, preparar = nothing }
	W.wear = W.require("client/Controllers/RockWearController")
	W.sculpt = W.require("shared/MineralEsculpido")
	W.wear.start()
	return W
end
local function look(W, rock)
	local v = W.wear.visual(rock)
	return if v ~= rock and v:GetAttribute("Esculpida") then v else nil
end

H.case("cada roca cercana son dos piezas y las iguales comparten malla", function()
	local W = world()
	local a = W.stone(V(0, 0, -8), { id = "Cobre", max = 12, attrs = { Fila = 2 } })
	local b = W.stone(V(9, 0, -8), { id = "Cobre", max = 12, attrs = { Fila = 2 } })
	H.run(3)
	H.truthy(look(W, a) and look(W, b), "las dos esculpidas")
	H.eq(#look(W, a):GetChildren(), 2, "piezas")
	H.eq(look(W, a):GetAttribute("Desgaste"), 0, "entera")
	H.run(30)
	local c = W.sculpt.cuentas()
	H.eq(W.count.most, 1, "una sola malla editable a la vez")
	H.eq(W.count.alive, 0, "todas sueltas")
	H.truthy(c.guardadas <= 5 and c.fallos == 0, "plantillas " .. c.guardadas .. ", fallos " .. c.fallos)
	local made = W.count.made
	for i = 1, 10 do W.stone(V(i * 4 - 20, 0, -20), { id = "Cobre", max = 12, attrs = { Fila = 2 } }) end
	H.run(5)
	H.eq(W.count.made, made, "diez rocas más no hacen mallas nuevas")
end)

H.case("con cada etapa cambia la figura; si aún no está hecha, se queda la que hay", function()
	local W = world()
	local rock = W.stone(V(0, 0, -8), { id = "Rubí", field = 8, max = 12, attrs = { Fila = 4 } })
	H.run(2)
	local before = look(W, rock)
	H.truthy(before, "esculpida")
	rock:SetAttribute("HP", 2)
	H.truthy(look(W, rock), "nunca se queda sin figura")
	H.run(6)
	H.eq(look(W, rock):GetAttribute("Desgaste"), 3, "al final, la de su etapa")
end)

H.case("al romperse salta en sus trozos", function()
	local W = world()
	local rock = W.stone(V(0, 0, -8), { id = "Oro", max = 12 })
	H.run(3)
	W.wear.preparar(rock, true)
	H.run(5)
	H.truthy(W.wear.romper(rock.Position, { grado = 3, mio = true, estilo = "derrumbe", material = "metal" }), "salta")
end)

H.case("sin mallas en el dispositivo vuelve el aspecto de antes", function()
	for _, how in { { broken = true }, { blocked = true } } do
		local W = world(how)
		local rock = W.stone(V(0, 0, -8), { id = "Cobre", max = 12 })
		H.run(70)
		H.eq(W.sculpt.tiene("Cobre"), false, "deja de intentarlo")
		H.eq(W.count.alive, 0, "nada retenido")
		H.truthy(W.wear.visual(rock) ~= rock and not look(W, rock), "aspecto de MineralHD")
	end
end)
H.finish("Esculpidos")
