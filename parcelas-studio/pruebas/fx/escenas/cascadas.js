// Los seis tipos de caída a pleno rendimiento, con una pared y una poza de mentira para dar escala.
exports.columnas = 3; exports.w = 460; exports.h = 320; exports.sky = [0.1, 0.1, 0.14]; exports.amb = 0.5;
exports.cam = { eye: [31, 9, 7], at: [2, 7.5, 0] };
exports.luau = `
local function pieza(s, p, c, mat, tr) local x = Instance.new("Part") x.Size = s x.CFrame = CFrame.new(p) x.Color = c x.Material = mat or Enum.Material.SmoothPlastic x.Transparency = tr or 0 x.Parent = workspace return x end
local TIPO = { agua = { Color3.fromRGB(84, 178, 226), Color3.fromRGB(110, 128, 112) }, hielo = { Color3.fromRGB(150, 220, 250), Color3.fromRGB(116, 142, 168) }, lava = { Color3.fromRGB(255, 104, 30), Color3.fromRGB(74, 60, 62) },
	arena = { Color3.fromRGB(236, 200, 132), Color3.fromRGB(170, 132, 88) }, chispa = { Color3.fromRGB(128, 208, 255), Color3.fromRGB(70, 74, 106) }, aceite = { Color3.fromRGB(64, 50, 66), Color3.fromRGB(112, 96, 88) } }
workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(31, 9, 7), Vector3.new(2, 7.5, 0))
FX.jugador.Character.HumanoidRootPart.CFrame = CFrame.new(90, 3, 0)
for _, t in { "agua", "hielo", "lava", "arena", "chispa", "aceite" } do
	local color, roca = TIPO[t][1], TIPO[t][2]
	local neon = if t == "lava" or t == "chispa" then Enum.Material.Neon else nil
	local todo = { pieza(Vector3.new(90, 1, 90), Vector3.new(20, -0.5, 0), roca:Lerp(Color3.new(), 0.25)), pieza(Vector3.new(2, 40, 80), Vector3.new(-2, 20, 0), roca), pieza(Vector3.new(16, 0.3, 21), Vector3.new(7.5, 0.1, 0), color:Lerp(Color3.new(), 0.18), neon), pieza(Vector3.new(2, 5, 1), Vector3.new(13, 2.5, 13), Color3.fromRGB(226, 190, 90)) }
	local l = pieza(Vector3.new(0.5, 26, 12), Vector3.new(0, 13, 0), color, neon, 0.2)
	for k, v in { Tipo = t, Ancho = 12, Alto = 26, Suelo = 0, Poza = 9 } do l:SetAttribute(k, v) end
	local a = Instance.new("Attachment") a.CFrame = CFrame.new(1.8, 13, 0) a.Parent = l l:AddTag("Cascada") table.insert(todo, l)
	FX.avanza(4.2) foto(t)
	for _, p in todo do p:Destroy() end FX.avanza(2.5)
end
`;
