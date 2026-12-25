-- Imágenes y mallas ya terminadas: se guardan como contenido fijo y se suelta la copia editable.
-- Roblox reserva muy poca memoria para EditableImage y EditableMesh en el cliente, y cada malla vacía
-- aparta mucha más de la que usa. Con unos ocho minerales tallados se acababa, y a partir de ahí no se
-- podían crear ni mallas ni iconos nuevos (prueba de josemi del 25-12: a los seis minutos de jugar).
-- CreateDataModelContentAsync copia el resultado fuera de esa reserva. Es lo que recomienda Roblox
-- cuando la imagen o la malla ya no va a cambiar. Cede el hilo: no llamar desde RenderStepped.
local AssetService = game:GetService("AssetService")

local Fijo = {}
local blocked = false -- el motor no lo tiene o no lo permite: no volver a intentarlo

-- Contenido fijo con lo que hay ahora en la copia editable, o nil si no se puede. No destruye nada:
-- quien llama suelta la editable cuando ya no la use nadie.
function Fijo.contenido(editable: any): any
	if blocked then
		return nil
	end
	local ok, result, content = pcall(function()
		return (AssetService :: any):CreateDataModelContentAsync((Content :: any).fromObject(editable))
	end)
	if not ok then
		blocked = true
		return nil
	end
	return if result == Enum.CreateContentResult.Success then content else nil
end

return Fijo
