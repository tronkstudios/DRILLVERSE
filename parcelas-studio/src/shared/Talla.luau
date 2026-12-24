-- Geometría generada en Edición con herramientas/Construir formas.luau.
-- Un único molde compartido por forma. Los clientes no calculan uniones.
local Talla={}
local Rep=game:GetService("ReplicatedStorage")
local library
local function get(name)
	if not name then return nil end
	if not library or not library.Parent then library=Rep:FindFirstChild("TallasDrillverse") end
	return library and library:FindFirstChild(name)
end
function Talla.has(name)
	return get(name)~=nil
end
function Talla.make(name)
	local model=get(name)
	if model then
		local obj=model:Clone()
		if name=="Rosca" then obj:SetAttribute("EjeEspiral",true) end
		obj.Name="Part"
		return obj
	end
	local obj=Instance.new("Part")
	obj.TopSurface=Enum.SurfaceType.Smooth
	obj.BottomSurface=Enum.SurfaceType.Smooth
	obj.Shape=if name=="Bola" then Enum.PartType.Ball elseif name=="Cilindro" then Enum.PartType.Cylinder else Enum.PartType.Block
	return obj
end
-- Tamaño en XYZ del cuerpo final. Los recortes de cilindros conservan el
-- eje X inicial de Roblox. Orientarlos aquí evita ajustes en cada dibujo.
function Talla.center(p)
	-- Una unión recuerda el marco de su primera pieza. El centro del contorno
	-- de la hélice, los ojos o la cinta puede quedar fuera de ese marco.
	local shift=p.CFrame:PointToObjectSpace(p.ExtentsCFrame.Position)
	if p:GetAttribute("EjeEspiral") then
		shift=Vector3.new(-2.10*p.Size.X/4.402904,2.75*p.Size.Y/5.890273,0)
	end
	if shift.Magnitude>.0001 then p.CFrame*=CFrame.new(-shift) end
end
function Talla.fit(p,size,cf)
	if p:GetAttribute("EjeZ") then
		p.Size=Vector3.new(size.Z,size.Y,size.X)
		p.CFrame=cf*CFrame.Angles(0,math.pi/2,0)
	else
		p.Size=size
		p.CFrame=cf
	end
	if p:IsA("PartOperation") then Talla.center(p) end
end
function Talla.shape(parent,name,style,size,cf,color,material)
	local p=Talla.make(style)
	p.Name=name
	Talla.fit(p,size,cf)
	p.Anchored=true
	p.CanCollide,p.CanQuery,p.CanTouch=false,false,false
	p.Material=material or Enum.Material.SmoothPlastic
	p.Color=color
	p.CastShadow=p.Material~=Enum.Material.Neon and size.X*size.Y*size.Z>.25
	p.Parent=parent
	return p
end
return Talla
