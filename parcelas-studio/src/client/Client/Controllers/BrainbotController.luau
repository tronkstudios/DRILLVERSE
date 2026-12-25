-- El taller de ayudantes enseña la mina, los ingresos y el coste antes de elegir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Brainbots = require(Shared.Config.Brainbots)
local BrainbotModels = require(Shared.BrainbotModels)
local NumberFormat = require(Shared.NumberFormat)
local CompraTaller = require(script.Parent.CompraTaller)
local Controls=require(script.Parent.Controles)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)

local COLORS = UiKit.COLORS
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local GOLD = Color3.fromRGB(255, 210, 80)

local player = Players.LocalPlayer
local BrainbotController = {}

local remote, fx
local window, state = nil, nil
local header = {}
local rows = {}
local oddsLabel
-- Comprar y mejorar van por el freno del taller de taladros: uno por ayudante, desde que se pide hasta que contesta,
-- aunque el estado nuevo llegue antes. Se manda lo que enseñaba el botón y el servidor no cobra otra cosa.
local FRENO, PREFIJO = "Upgrade", "Brainbot:"
local RELEVO = 1 -- s desde que se compra hasta que el mismo botón, que ya dice «Descansar», hace caso

local function rarityOf(def)
	return Brainbots.RARITY[def.rarity] or Brainbots.RARITY.C
end

local function costText(cost)
	local parts = { NumberFormat(cost.coins) .. " monedas" }
	if cost.scrap > 0 then
		table.insert(parts, cost.scrap .. " chatarra")
	end
	if cost.minerals > 0 then
		table.insert(parts, cost.minerals .. " minerales")
	end
	if cost.cores > 0 then
		table.insert(parts, cost.cores .. " núcleo")
	end
	return table.concat(parts, " · ")
end

local function render()
	if not window or not state then
		return
	end
	header.coins.Text=NumberFormat(state.coins or 0).." monedas"
	header.scrap.Text = "Chatarra: " .. NumberFormat(state.scrap or 0)
	header.cores.Text = "Núcleos: " .. NumberFormat(state.cores or 0)
	header.trophies.Text = "Trofeos: " .. NumberFormat(state.trophies or 0)
	for _, info in state.bots or {} do
		local row = rows[info.id]
		local def = Brainbots.byId[info.id]
		if row and def then
			local working = state.active == info.id
			row.visto = if not info.owned then { precio = info.price } elseif info.nextCost then { precio = info.nextCost.coins, nivel = info.level } else nil
			local espera = row.visto ~= nil and CompraTaller.pidiendo(FRENO, PREFIJO .. info.id, row.visto)
			if info.owned and row.act and row.act[1] == "buy" then
				row.desde = os.clock() + RELEVO
			end
			local gain=info.gain or 0
			local money=if gain>=100 then NumberFormat(math.floor(gain+.5)) else string.format("%.1f",gain)
			row.level.Text=(if info.owned then "Nv. "..info.level.."  ·  " else "").."+"..money.." monedas por minuto"
			row.power.Text=if working then "Picando en "..(state.mine or "tu mina") else (rarityOf(def).name.." · Puesto extra")
			row.power.TextColor3=if working then Color3.fromRGB(102,255,194) else COLORS.soft
			row.box.BackgroundColor3=if working then Color3.fromRGB(21,72,77) else COLORS.row
			local offset=if working then -40 elseif info.owned then -20 else 0
			row.box.LayoutOrder=offset+row.index
			row.action.frame.SelectionOrder=offset*2+row.index*2
			row.upgrade.frame.SelectionOrder=row.action.frame.SelectionOrder+1
			if not info.unlocked and not info.owned then
				row.action.setText("Se abre en " .. info.zoneName)
				row.action.setColor(COLORS.row)
				row.cost.Text = ""
				row.act = nil
			elseif not info.owned then
				row.action.setText(if espera then CompraTaller.ESPERA else "Comprar")
				row.action.setColor(COLORS.green)
				row.cost.Text = NumberFormat(info.price) .. " monedas"
				row.act = { "buy", info.id }
			else
				row.action.setText(working and "Descansar" or (state.active~="" and "Relevar" or "Trabajar"))
				row.action.setColor(working and COLORS.row or COLORS.green)
				row.act = { "work", working and "" or info.id }
				if info.nextCost then
					row.cost.Text = "Mejorar: " .. costText(info.nextCost)
						.. (info.stored and string.format(" (tienes %s en el almacén)", NumberFormat(info.stored)) or "")
				else
					row.cost.Text = "Nivel máximo"
				end
			end
			row.upgrade.setText(if espera then CompraTaller.ESPERA else "Mejorar")
			row.upgrade.frame.Visible = info.owned and info.nextCost ~= nil
		end
	end
end

local list
local function request(action, arg, visto)
	if not remote then
		return
	end
	local ok, accepted, message, snapshot=pcall(remote.InvokeServer,remote,action,arg,visto)
	if ok and type(snapshot) == "table" then
		state = snapshot
		render()
		if accepted and action=="work" and list then list.CanvasPosition=Vector2.zero end
	elseif not ok then
		warn("[Taller de combate] sin respuesta",accepted)
	end
	return ok and accepted==true
end
local function paga(action, id, entry, boton)
	CompraTaller.pide(function(_, _, visto, contesta)
		task.spawn(function()
			contesta(request(action, id, visto))
		end)
	end, FRENO, PREFIJO .. id, entry.visto, boton.shake)
end

local function build()
	local gui=UiKit.new("ScreenGui",{Name="TallerBrainbots",ResetOnSpawn=false,DisplayOrder=12,ZIndexBehavior=Enum.ZIndexBehavior.Sibling},player:WaitForChild("PlayerGui"))
	window=UiKit.window(gui,"Brainbots","AYUDANTES","bbWorkshop",COLORS.purple,Vector2.new(754,580),{})
	window.ownCompact=true
	Controls.window(window.frame,window.close)
	window.frame.Cerrar.SelectionOrder=40
	local zoom=window.frame:FindFirstChildOfClass("UIScale")
	local hText=window.header:FindFirstChildWhichIsA("TextLabel")
	if hText then hText.Size=UDim2.new(.54,-68,0,38) end
	header.coins=UiKit.label(window.header,{Size=UDim2.new(.46,-73,0,30),Position=UDim2.new(.54,12,0,12),TextXAlignment=RIGHT,TextColor3=GOLD})
	for i,k in {"scrap","cores","trophies"} do
		header[k]=UiKit.label(window.frame,{Size=UDim2.new(.333,-10,0,21),Position=UDim2.new((i-1)/3,5,0,58),TextXAlignment=Enum.TextXAlignment.Center,TextColor3=COLORS.soft},true)
	end
	list=UiKit.grid(window.frame,{Name="Modelos",Size=UDim2.new(1,-16,1,-94),Position=UDim2.fromOffset(8,84)},Vector2.new(704,112))
	list.UIGridLayout:Destroy()
	UiKit.new("UIListLayout",{SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,8)},list)
	for i,def in Brainbots.List do
		local tier=rarityOf(def)
		local row=UiKit.box(list,{Name=def.id,LayoutOrder=i,Size=UDim2.new(1,-8,0,116)},COLORS.row,14)
		local entry={box=row,index=i,desde=0}
		entry.stage=UiKit.box(row,{Name="Vista",Size=UDim2.fromOffset(96,96),Position=UDim2.fromOffset(7,8)},UiKit.tint(tier.color,.6),11,true)
		UiKit.viewport(entry.stage,BrainbotModels.build(def,false,true),{Size=UDim2.fromScale(1,1)},math.pi-.55+math.rad(22))
		local function line(name,text,tint,plain)
			return UiKit.label(row,{Name=name,Text=text,TextColor3=tint,TextXAlignment=LEFT},plain)
		end
		entry.name=line("Nombre",def.name,tier.color:Lerp(Color3.new(1,1,1),.42),false)
		entry.power=line("Especial","",COLORS.soft,true)
		entry.desc=line("Historia",def.blurb or "",COLORS.soft,true)
		entry.level=line("Nivel","",GOLD,true)
		entry.cost=line("Coste","",Color3.new(1,1,1),true)
		entry.cost.TextWrapped=true
		entry.action=UiKit.button(row,{Name="Accion",SelectionOrder=i*2},"Ver",COLORS.row,nil,function()
			if not entry.act then
				entry.action.shake()
			elseif entry.act[1]=="buy" then
				paga("buy",def.id,entry,entry.action)
			elseif os.clock()>=entry.desde then
				request(entry.act[1],entry.act[2])
			end
		end)
		entry.upgrade=UiKit.button(row,{Name="Mejorar",SelectionOrder=i*2+1},"Mejorar",COLORS.orange,nil,function()
			if entry.visto then
				paga("upgrade",def.id,entry,entry.upgrade)
			end
		end)
		rows[def.id]=entry
	end
	oddsLabel=UiKit.label(list,{Name="Botin",LayoutOrder=90,Size=UDim2.new(1,-14,0,72),TextXAlignment=LEFT,TextWrapped=true,TextColor3=COLORS.soft},true)
	local top=UiKit.button(list,{Name="AlInicio",LayoutOrder=91,SelectionOrder=35,Size=UDim2.new(1,-12,0,48)},"Volver al primer ayudante",COLORS.blue,nil,function()
		list.CanvasPosition=Vector2.zero
		if Controls.pad() then
			local first
			for _,r in rows do if not first or r.box.LayoutOrder<first.box.LayoutOrder then first=r end end
			if first then game.GuiService.SelectedObject=first.action.frame end
		end
	end)
	local function place(f,x,y,w,h)
		f.Position=UDim2.fromOffset(x,y)
		f.Size=UDim2.fromOffset(w,h)
	end
	local function layout()
		local a=Ui.available(gui)
		if a.X<190 or a.Y<156 then return end
		local scale=math.clamp(math.min(a.X/1100,a.Y/725),1,1.22)
		zoom:SetAttribute("Fija",scale)
		zoom:SetAttribute("Base",scale)
		zoom.Scale=scale
		local w,h=math.min(804,math.floor((a.X-32)/scale)),math.min(620,math.floor((a.Y-32)/scale))
		window.frame.Size=UDim2.fromOffset(w,h)
		window.frame.Position=UDim2.fromScale(.5,.5)
		local room=w-42
		oddsLabel.Size=UDim2.new(1,-14,0,if w<510 then 106 else 68)
		local tiny=room<565
		local icon=if tiny then 78 else 96
		for _,e in rows do
			e.box.Size=UDim2.new(1,-8,0,if tiny then 184 else 116)
			local left=icon+15
			local wide=room-left-(if tiny then 7 else 231)
			place(e.stage,7,9,icon,icon)
			place(e.name,left,6,wide,24)
			place(e.power,left,32,wide,18)
			place(e.level,left,54,wide,20)
			e.desc.Visible=not tiny
			if tiny then
				place(e.cost,8,90,room-16,34)
				local half=math.floor((room-24)*.46)
				place(e.upgrade.frame,8,129,half,46)
				place(e.action.frame,half+16,129,room-half-24,46)
			else
				place(e.desc,left,79,wide,24)
				place(e.upgrade.frame,room-220,10,95,48)
				place(e.action.frame,room-117,10,111,48)
				place(e.cost,room-218,62,208,46)
			end
		end
	end
	Ui.onResize(gui,layout)
	layout()
	window.layout=layout
	CompraTaller.alCambiar(render)
end

local function renderOdds()
	if not oddsLabel or not state or type(state.odds) ~= "table" then
		return
	end
	local parts = {}
	for _, line in state.odds do
		table.insert(parts, line.label .. ": " .. line.text)
	end
	oddsLabel.Text = "Botín de los bichos  ·  " .. table.concat(parts, "  ·  ")
end

function BrainbotController.open(snapshot,selected: string?)
	if not remote then return end
	if not window then
		build()
	end
	if type(snapshot) == "table" then
		state = snapshot
	else
		request("state")
	end
	render()
	renderOdds()
	window.layout()
	window.open()
	list.CanvasPosition=Vector2.zero
	if selected and rows[selected] then
		local entry=rows[selected]
		entry.box.LayoutOrder=-99
		entry.action.frame.SelectionOrder=-200
		if Controls.pad() then game.GuiService.SelectedObject=entry.action.frame end
	end
end

function BrainbotController.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remote = remotes:WaitForChild("Brainbot", 30)
	fx = remotes:WaitForChild("BrainbotFx", 30)
	if not remote or not fx then
		warn("[BrainbotController] faltan Remotes.Brainbot o BrainbotFx: ¿arrancó BrainbotService?")
		return
	end
	fx.OnClientEvent:Connect(function(kind, snapshot)
		if kind == "open" then
			BrainbotController.open(snapshot)
		elseif kind == "state" and type(snapshot) == "table" then
			state = snapshot
			if window and window.frame.Visible then
				render()
			end
		end
	end)
	remotes:WaitForChild("OpenShop").OnClientEvent:Connect(function(key)
		if key == "Brainbots" then
			BrainbotController.open()
		end
	end)
	-- Botín del PvE: aviso corto con lo conseguido (el servidor ya lo guardó).
	local pveFx = remotes:WaitForChild("PveFx", 30)
	if pveFx then
		local Toasts = require(script.Parent.Toasts)
		pveFx.OnClientEvent:Connect(function(kind, info)
			if kind ~= "loot" or type(info) ~= "table" then
				return
			end
			local parts = {}
			if (info.scrap or 0) > 0 then
				table.insert(parts, "+" .. info.scrap .. " chatarra")
			end
			if (info.cores or 0) > 0 then
				table.insert(parts, "+" .. info.cores .. " núcleo")
			end
			if #parts > 0 then
				Toasts.show(table.concat(parts, " · "))
			end
		end)
	end
end

return BrainbotController
