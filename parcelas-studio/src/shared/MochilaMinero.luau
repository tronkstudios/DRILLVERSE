-- Lámina 027. Doble ribete de oro, chapa turquesa, piedra de cierre,
-- tres testigos de esmalte y una corona de gemas según el peso del mineral.
-- Se monta solo en el cliente y solo en robots de trabajo próximos.
local Talla = require(script.Parent.Talla)
local Bag = {}
local C, A, V, rgb = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local metal, glow = Enum.Material.Metal, Enum.Material.Neon
local navy, ink = rgb(21,30,73), rgb(14,24,52)
local gold, honey = rgb(255,195,57), rgb(201,104,23)
local teal, jade, scarlet = rgb(12,164,188), rgb(80,255,140), rgb(206,46,57)
-- Escala, altura y distancia de la espalda respecto al centro en reposo.
local fit = {
	tracked={.84,-.24,1.12}, walker={.91,.08,1.02}, flyer={.79,-.08,1.32},
	crawler={.82,.20,1.51}, big={1.16,.22,1.27}, wheeler={.91,.14,1.33}, mole={.88,-.04,1.48},
	Minibot={.75,-.24,1.23}, ["@Pumpum"]={.98,.02,1.12}, ["@Tostavuela"]={.7,-.12,1.07},
	["@Cangrejillo"]={.8,.17,1.36},
}
local facets = {
	{-.36,.58,.02,.37,.57,-.16,.32,rgb(253,76,151),1},
	{.34,.58,.04,.42,.64,.26,-.32,rgb(255,161,33),1},
	{-.1,.64,.16,.47,.77,.13,.06,rgb(55,224,255),2},
	{-.54,.62,-.08,.32,.72,.16,.53,rgb(156,91,254),2},
	{.09,.77,-.08,.49,1.12,-.08,-.14,rgb(45,221,255),3},
	{.52,.68,-.05,.34,.86,.21,-.57,rgb(234,65,161),3},
}
function Bag.mount(model, body, pivot)
	local size = fit[model.Name] or fit[model:GetAttribute("Cuerpo")] or fit.walker
	local s = size[1] * model:GetScale()
	local frame = body.CFrame * pivot:Inverse() * C(0,size[2]*s/size[1],size[3]*s/size[1])
	local bin = Instance.new("Model")
	bin.Name = "Mochila"
	local b = { model=bin, jewels={}, bars={}, body=body, count=-1, size=s }
	local function shape(name, form, w, h, d, x, y, z, tint, mat, rot, articulated)
		local at = frame * C(x*s,y*s,z*s) * (rot or CFrame.identity)
		local p = Talla.shape(bin,name,form,V(w,h,d)*s,at,tint,mat)
		p.CastShadow, p.Massless, p.Anchored = false,true,false
		local weld = Instance.new(if articulated then "Weld" else "WeldConstraint")
		if articulated then weld.C0 = body.CFrame:ToObjectSpace(p.CFrame) end
		weld.Part0, weld.Part1, weld.Parent = body,p,p
		return p,weld
	end
	shape("Depósito","Suave",1.58,1.39,.9,0,-.045,0,navy,metal)
	shape("Esmalte","Bisel",1.39,1.16,.37,0,-.105,.316,teal)
	shape("Zócalo","Bisel",1.43,.2,.91,0,-.65,0,ink,metal)
	shape("Borde","Bisel",1.72,.27,1.02,0,.49,0,honey,metal)
	shape("Latón","Bisel",1.79,.16,1.08,0,.6,0,gold,metal)
	shape("Interior","Bisel",1.48,.065,.82,0,.665,0,ink)
	for _, side in {-1,1} do
		shape("Correa","Bisel",.145,1.1,.19,side*.5,-.105,.459,scarlet)
		shape("Refuerzo","Bisel",.21,.34,.21,side*.5,.34,.49,rgb(171,209,225),metal,A(0,0,-.23*side))
		shape("Bolsillo","Bisel",.39,.60,.67,side*.87,-.14,.056,honey,metal)
		shape("Solapa","Bisel",.45,.26,.74,side*.89,.05,.08,gold,metal)
		shape("Aleta","Ala",.23,.77,.35,side*.88,.36,-.055,gold,metal,A(0,0,-.46*side))
	end
	shape("Engaste","Sello",.71,.71,.18,0,.388,.57,ink,metal)
	shape("Filigrana","Diamante",.53,.61,.215,0,.403,.645,gold,metal)
	b.seal=shape("Jade","Diamante",.39,.455,.21,0,.407,.731,jade,glow)
	for i=1,3 do
		local y=-.52+(i-1)*.178
		shape("Bisel","Visor",.57,.156,.087,0,y,.52,ink)
		b.bars[i]=shape("Luz"..i,"Visor",.46,.096,.065,0,y,.561,navy)
	end
	for i, v in facets do
		local p,w = shape("Mena"..i,"Cristal",v[4],v[5],v[4]*.86,v[1],v[2],v[3],v[8],Enum.Material.SmoothPlastic,A(v[6],i,v[7]),true)
		p.Transparency=1
		b.jewels[i]={p=p, w=w, origin=w.C0, min=v[9], tint=v[8]}
	end
	bin.Parent=body
	return b
end

function Bag.refresh(b, count, cap, tint, phase, calm, now)
	local level=math.clamp(math.ceil(count/math.max(1,cap)*3),0,3)
	local old=b.count
	if old~=count or b.tint~=tint or b.phase~=phase then
		b.count, b.tint, b.phase = count, tint, phase
		if old>=0 and count>old and not calm then b.lift=now end
		b.seal.Color=if phase=="entrega" then gold elseif level==3 then rgb(255,243,92) else jade
		for i,p in b.bars do
			p.Color=if i<=level then (if level==3 then gold else jade) else ink
			p.Material=if i<=level then glow else Enum.Material.SmoothPlastic
		end
		for i,row in b.jewels do
			row.p.Transparency=if row.min<=level then 0 else 1
			row.p.Color=if tint and i%2==1 then row.tint:Lerp(tint,.71) else row.tint
		end
	end
	if b.lift then
		local u=if calm then 1 else math.clamp((now-b.lift)/.42,0,1)
		local dy=math.sin(math.pi*u)*(1-u)*.48*b.size
		for i,row in b.jewels do row.w.C0=row.origin*C(0,dy*(1+i*.06),0) end
		if u==1 then b.lift=nil end
	end
	return old>=0 and count>old
end

return Bag
