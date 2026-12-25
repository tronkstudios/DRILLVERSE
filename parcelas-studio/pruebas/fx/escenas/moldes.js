// Los moldes de los fragmentos con las proporciones de cada material, quietos y grandes, para juzgar la silueta.
exports.columnas = 4; exports.w = 420; exports.h = 230; exports.sky = [0.2, 0.2, 0.25]; exports.amb = 0.45;
exports.cam = { eye: [0, 3, 13], at: [0, 1, 0] };
exports.luau = `
local Talla = FX.pide("shared/Talla")
local lista = {}
local r = Random.new(3)
for _, n in { "Roca", "Cristal", "Ala", "Cono" } do
	for _, p in lista do p:Destroy() end table.clear(lista)
	for i = 1, 5 do
		local p = Talla.make(n) p.Color = Color3.fromRGB(170, 160, 160) p.Material = Enum.Material.Slate
		local m = r:NextNumber(1.4, 2.2) p.Size = Vector3.new(m * r:NextNumber(0.7, 1.1), m * r:NextNumber(0.8, 1.5), m * r:NextNumber(0.6, 1))
		p.CFrame = CFrame.new(i * 3 - 9, 1.5, 0) * CFrame.Angles(r:NextNumber(0, 6), r:NextNumber(0, 6), 0) p.Parent = workspace table.insert(lista, p)
	end
	foto(n)
end
`;
