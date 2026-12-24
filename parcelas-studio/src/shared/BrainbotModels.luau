-- Fachada para el taller y la escena de la geoda. Comparten la geometría
-- articulada del mismo ayudante que después trabaja en la mina.
local Models=require(script.Parent.Models)
local BrainbotModels={}
function BrainbotModels.build(def,shiny,_detail)
	local m=Models.miner("@"..def.id..(if shiny then "+G" else ""))
	m.Name=def.id
	m:SetAttribute("BrainbotId",def.id)
	m:SetAttribute("Height",m:GetExtentsSize().Y)
	m:SetAttribute("CoreY",Models.MINER_HEIGHT["@"..def.id])
	m:SetAttribute("Parts",#m:GetChildren())
	return m
end
return BrainbotModels
