// Las seis firmas de rotura (filas) en cinco instantes (columnas), con la misma roca y el mismo mineral.
exports.columnas = 5; exports.w = 440; exports.h = 300; exports.sky = [0.16, 0.15, 0.2]; exports.amb = 0.42;
exports.cam = { eye: [2, 8, 15], at: [0, 2, 0] };
exports.luau = `
local Roca = FX.pide("client/Controllers/FxRoca")
local piso = Instance.new("Part") piso.Name = "Piso" piso.Size = Vector3.new(60, 1, 60) piso.CFrame = CFrame.new(0, -0.5, 0) piso.Color = Color3.fromRGB(104, 92, 92) piso.Parent = workspace
local GRADO, MATERIAL = GRADO or 2, MATERIAL or "stone"
for nivel = 1, 6 do
	local r = FX.roca(Vector3.new(0, 2, 0), 4, { piedra = Color3.fromRGB(150 - nivel * 12, 146 - nivel * 13, 154 - nivel * 9) })
	local i = { mio = true, fuente = "mano", mineral = "Oro", rareza = GRADO, grado = GRADO, nivel = nivel, material = MATERIAL, color = Color3.fromRGB(90, 190, 255), piedra = r.Color, posicion = Vector3.new(0, 2, 0), roca = nil, suelo = 0, radio = 2.4, calor = 0 }
	r:Destroy()
	Roca.rotura(i)
	local t0 = 0
	for _, t in { 0.05, 0.15, 0.3, 0.55, 0.95 } do FX.avanza(t - t0) t0 = t foto("capa " .. nivel) end
	FX.avanza(3)
end
`;
