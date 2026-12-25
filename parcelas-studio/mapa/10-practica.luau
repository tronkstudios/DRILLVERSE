-- 10. ENTRADA A LA SALA DE PRÁCTICA (josemi, 25-12: «activar la sala de entrenamiento en un punto local jugable que se abra
-- con una acción visible para ratón, mando y tacto»). Solo el sitio: una pieza invisible en la plaza, junto a la puerta de
-- Bosque Salvaje y fuera del camino. El pórtico, el cartel y el botón «Entrar» los dibuja en cada pantalla
-- client/Client/Combat/PracticaPuerta, si Combate.PRACTICA está puesto. Se puede repetir.
local map = workspace.Map
local old = map:FindFirstChild("PracticaEntrada")
if old then old:Destroy() end
local entrada = Instance.new("Part")
entrada.Name, entrada.Size, entrada.Transparency = "PracticaEntrada", Vector3.new(11, 10, 11), 1
entrada.Anchored, entrada.CanCollide, entrada.CanTouch, entrada.CanQuery = true, false, false, false
entrada.CFrame = CFrame.lookAt(Vector3.new(74, 7, 54), Vector3.new(0, 7, 60))
entrada:AddTag("PracticaEntrada")
entrada.Parent = map
return "entrada a la práctica: " .. #game:GetService("CollectionService"):GetTagged("PracticaEntrada") .. " pieza en " .. tostring(entrada.Position)
