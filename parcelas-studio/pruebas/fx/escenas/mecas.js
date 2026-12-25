// La llegada y las ocho habilidades del meca (filas) en cuatro instantes (columnas). El meca es un muñeco de bloques: solo da la escala.
exports.columnas = 4; exports.w = 330; exports.h = 230; exports.sky = [0.2, 0.2, 0.27]; exports.amb = 0.5;
exports.cam = { eye: [17, 13, 13], at: [-1, 3.5, -8] };
exports.luau = `
local function pieza(s, p, c) local x = Instance.new("Part") x.Size = s x.CFrame = CFrame.new(p) x.Color = c x.Parent = workspace return x end
pieza(Vector3.new(120, 1, 120), Vector3.new(0, -0.5, 0), Color3.fromRGB(112, 106, 110))
workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(17, 13, 13), Vector3.new(-1, 3.5, -8))
local R, A = Color3.fromRGB(200, 40, 46), Color3.fromRGB(40, 70, 160)
for _, s in { -1, 1 } do pieza(Vector3.new(1.8, 4.6, 2), Vector3.new(s * 1.6, 2.3, 0), A) pieza(Vector3.new(1.8, 4, 2), Vector3.new(s * 4, 6.4, 0), R) end
pieza(Vector3.new(5.6, 4.2, 3.4), Vector3.new(0, 7, 0), R) pieza(Vector3.new(2.2, 1.8, 2.2), Vector3.new(0, 10, 0), Color3.fromRGB(240, 190, 70))
local rocas = { Vector3.new(3, 1.6, -10), Vector3.new(-4, 1.6, -13), Vector3.new(0.5, 1.6, -17) }
for _, p in rocas do pieza(Vector3.new(3, 3.2, 3), p, Color3.fromRGB(150, 140, 150)) end
FX.jugador.Character.HumanoidRootPart.CFrame = CFrame.new(0, 8, 0)
local E = FX.pide("client/Controllers/FxMecas").EVENTOS
local function tira(nombre, fn, tiempos) fn() local t0 = 0 for _, t in tiempos do FX.avanza(t - t0) t0 = t foto(nombre) end FX.avanza(3) end
tira("llegada", function() E.meca_llegada({ posicion = Vector3.new(0, 0, 0), mio = true, escala = 1 }) end, { 0.08, 0.24, 0.45, 0.8 })
for _, h in { { "Embestida", { 0.06, 0.18, 0.32, 0.6 } }, { "Pisoton", { 0.06, 0.16, 0.34, 0.7 } }, { "Lanza", { 0.05, 0.12, 0.22, 0.4 } }, { "Erupcion", { 0.14, 0.32, 0.55, 0.9 } }, { "Salva", { 0.12, 0.28, 0.42, 0.62 } }, { "Helice", { 0.12, 0.32, 0.55, 0.8 } }, { "AgujeroNegro", { 0.12, 0.4, 0.8, 1.1 } }, { "GigaFin", { 0.1, 0.24, 0.42, 0.9 } } } do
	local clave, tiempos = h[1], h[2]
	tira(clave, function() E.meca_habilidad({ clave = clave, origen = Vector3.new(0, 0, 0), direccion = Vector3.new(0, 0, -1), alcance = 17, rocas = rocas, mio = true, escala = 1 }) end, tiempos)
end
`;
