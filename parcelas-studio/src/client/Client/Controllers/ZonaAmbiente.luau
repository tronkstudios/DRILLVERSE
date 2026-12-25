-- Luz propia de cada zona, solo en tu pantalla: en el Bosque de Setas el aire se vuelve violeta y más
-- oscuro, y así se ven las luciérnagas, las esporas y las setas que brillan. Son tintes suaves: se nota al
-- cruzar de una zona a otra, y los minerales conservan su color.
-- Lo llama ZoneController al cambiar de zona. Usa su propio ColorCorrectionEffect (no pisa el de
-- Navidad ni los del combate) y no toca la hora ni la niebla, que las cambia el mecha.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local RGB = Color3.fromRGB
local TIME = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local NONE = { TintColor = Color3.new(1, 1, 1), Brightness = 0, Contrast = 0, Saturation = 0 }
local LOOKS = {
	[2] = { TintColor = RGB(206, 190, 255), Brightness = -0.06, Contrast = 0.08, Saturation = 0.12 },
	[3] = { TintColor = RGB(236, 252, 255), Brightness = 0.02, Contrast = 0.02, Saturation = 0.14 },
	[4] = { TintColor = RGB(255, 240, 216), Brightness = 0, Contrast = 0.05, Saturation = -0.04 },
	[5] = { TintColor = RGB(228, 232, 255), Brightness = 0, Contrast = 0.07, Saturation = 0.14 },
	[6] = { TintColor = RGB(255, 236, 208), Brightness = -0.03, Contrast = 0.08, Saturation = -0.06 },
	[7] = { TintColor = RGB(224, 242, 255), Brightness = 0.02, Contrast = 0.04, Saturation = 0.02 },
	[8] = { TintColor = RGB(255, 226, 204), Brightness = -0.01, Contrast = 0.09, Saturation = 0.12 },
	[9] = { TintColor = RGB(255, 243, 216), Brightness = 0.02, Contrast = 0.04, Saturation = 0.06 },
	[10] = { TintColor = RGB(240, 247, 255), Brightness = 0.03, Contrast = 0.03, Saturation = 0.12 },
	[11] = { TintColor = RGB(244, 250, 230), Brightness = -0.01, Contrast = 0.08, Saturation = -0.04 },
	[12] = { TintColor = RGB(216, 224, 255), Brightness = -0.04, Contrast = 0.1, Saturation = 0.04 },
}

local ZonaAmbiente = {}
local effect

function ZonaAmbiente.set(zone: number?)
	local look = zone and LOOKS[zone] or NONE
	if not effect then
		if look == NONE then
			return
		end
		effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "AmbienteZona"
		effect.Parent = Lighting
	end
	TweenService:Create(effect, TIME, look):Play()
end

return ZonaAmbiente
