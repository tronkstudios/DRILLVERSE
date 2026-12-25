-- El antiguo panel de Tesoros, ya retirado (Config/Treasures.ON = false; josemi, 25-12-2026). Se queda como puente:
-- el botón de la Mochila que lo abría lleva ahora a la COLECCIÓN, donde también se lucen los tesoros ya ganados.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ColeccionPanel = require(script.Parent.ColeccionPanel)
local VitrinaController = require(script.Parent.VitrinaController)

local LuckPanel = {}

function LuckPanel.open()
	ColeccionPanel.open()
end

-- El botón de la mochila (lo pasa Inventory): punto rojo cuando hay una pieza nueva.
function LuckPanel.aviso(button)
	ColeccionPanel.aviso(button)
end

function LuckPanel.start()
	ColeccionPanel.start()
	VitrinaController.start() -- la urna a la espalda, la tuya y las de los demás
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("State").OnClientEvent:Connect(ColeccionPanel.estado)
end

return LuckPanel
