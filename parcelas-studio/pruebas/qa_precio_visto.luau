-- Precio a la vista (25-12, josemi: «abro Setas y 0,5 s después RobotShop muestra 44 pero BuyMiner cobra 180. Si
-- cambia, refrescar y volver a confirmar sin cargo») y primer abono de verdad. La regla es Shared/Compra.
local V = H.Vector3
CF.Lerp = function(_, b)
	return b
end

local function setup(o)
	local W = H.server({
		extraStubs = {
			["shared/Models"] = {
				drillTool = function(def)
					local tool = Instance.new("Tool")
					tool.Name = def.name
					tool:SetAttribute("DrillId", def.id)
					return tool
				end,
				applySkin = function() end,
				miner = function(id)
					local model = Instance.new("Model")
					model.Name = id
					local root = Instance.new("Part", model)
					root.Name = "Root"
					root.CFrame = CFrame.new(0, 0, 0)
					model.PrimaryPart = root
					return model
				end,
				MINER_HEIGHT = setmetatable({}, { __index = function() return 1.5 end }),
				isFlyer = function() return false end,
				rewrite = function() end,
			},
			["server/Services/PlotService"] = {
				assign = function() end, rockBroken = function() end, release = function() end,
				ownerOf = function() return nil end, refresh = function() end, get = function() return nil end,
			},
		},
	})
	local map = W.STUBS["server/Services/MapService"]
	map.fieldAt = function() return nil end
	map.fields = {}
	map.PLOT_FLOOR = 0.6
	W.MS = W.require("server/Services/MinerService")
	W.MS.start()
	H.run(0)
	W.RobotWork = W.require("shared/RobotWork")
	W.Miners = W.require("shared/Config/Miners")
	W.Packs = W.require("shared/Config/MochilasRobots")
	W.Sales = W.require("server/Services/VentaRobotsService")
	local player, data = W.join({ userId = o.userId, position = V.new(0, 5, 0) })
	H.run(3)
	return W, player, data
end
local function work(W, player, ...)
	local remote, args = W.remotes.Request.Parent:FindFirstChild("RobotWork"), table.pack(...)
	local result
	task.spawn(function()
		result = table.pack(remote.OnServerInvoke(player, table.unpack(args, 1, args.n)))
	end)
	H.run(0.2)
	return table.unpack(result, 1, result.n)
end
local function packets(player, mark)
	local out = {}
	for _, call in H.sent("RobotState", player, mark) do
		table.insert(out, call[1] or call.args[1])
	end
	return out
end

H.case("al abrir Setas la tienda recibe los precios nuevos en menos de 0,3 s", function()
	local W, player, data = setup({ userId = 9601 })
	data.coins = 5000
	H.run(3)
	local old = W.Formulas.minerPrice(W.Miners.byId.Minibot, data)
	local mark = H.mark()
	data.zones = 2
	H.run(0.3)
	local list = packets(player, mark)
	H.eq(#list, 1, "un solo aviso")
	local new = W.Formulas.minerPrice(W.Miners.byId.Minibot, data)
	print(string.format("        Minibot: %d antes de abrir Setas, %d después", old, new))
	H.truthy(new > old)
	H.eq(list[1].robots.Minibot.price, new) H.eq(list[1].zones, 2)
	mark = H.mark()
	H.run(6)
	H.eq(#packets(player, mark), 0, "y no se repite")
end)

H.case("si ha cambiado el precio no cobra nada, manda el de ahora y pide otro toque", function()
	local W, player, data = setup({ userId = 9602 })
	data.coins = 5000
	local seen = W.Formulas.minerPrice(W.Miners.byId.Minibot, data)
	data.zones = 2 -- sin dar tiempo a refrescar
	local now = W.Formulas.minerPrice(W.Miners.byId.Minibot, data)
	local mark = H.mark()
	local ok, text, info = W.request(player, "BuyMiner", "Minibot", { precio = seen })
	H.eq(ok, false) H.eq(data.coins, 5000, "no se cobra nada") H.eq(data.miners.Minibot or 0, 0)
	H.eq(info.motivo, "precio") H.eq(info.precio, now)
	H.truthy(string.find(text, tostring(now), 1, true), "dice el precio nuevo: " .. tostring(text))
	H.run(0.1)
	H.eq(packets(player, mark)[1].robots.Minibot.price, now, "la tienda se refresca al momento")
	ok, text, info = W.request(player, "BuyMiner", "Minibot", { precio = now })
	H.eq(ok, true) H.eq(data.coins, 5000 - now, "al confirmar, un solo cargo") H.eq(data.miners.Minibot, 1)
end)

H.case("sin precio, o con uno inventado, no se compra ni se cobra", function()
	local W, player, data = setup({ userId = 9603 })
	data.coins = 5000
	local price = W.Formulas.minerPrice(W.Miners.byId.Minibot, data)
	for _, bad in { 1, "44", { precio = "44" }, { precio = 0 / 0 }, { precio = -price }, { precio = price - 1 }, { precio = math.huge }, { precio = { price } }, {} } do
		H.eq((W.request(player, "BuyMiner", "Minibot", bad)), false)
	end
	H.eq((W.request(player, "BuyMiner", "Minibot")), false, "sin precio")
	H.eq(data.coins, 5000) H.eq(data.miners.Minibot or 0, 0)
	data.coins = price - 1
	local ok, _, info = W.request(player, "BuyMiner", "Minibot", { precio = price })
	H.eq(ok, false) H.eq(info.motivo, "monedas") H.eq(info.falta, 1) H.eq(data.coins, price - 1)
	H.eq((W.request(player, "BuyMiner", "NoExiste", { precio = 1 })), false)
	H.eq((W.request(player, "BuyMiner", { id = "Minibot" }, { precio = price })), false)
end)

H.case("mejorar un robot y comprar sitio, igual: un toque de más no cobra el nivel siguiente", function()
	local W, player, data = setup({ userId = 9604 })
	data.coins, data.miners.Minibot = 1e6, 1
	local first = W.RobotWork.upgradeCost(data, "Minibot")
	H.eq((work(W, player, "Upgrade", "Minibot", { precio = first })), true)
	H.eq(data.minerLevels.Minibot, 1) H.eq(data.coins, 1e6 - first)
	local second = W.RobotWork.upgradeCost(data, "Minibot")
	H.truthy(second > first)
	local mark = H.mark()
	local ok, _, info = work(W, player, "Upgrade", "Minibot", { precio = first }) -- el segundo toque, con el precio de antes
	H.eq(ok, false) H.eq(info.motivo, "precio") H.eq(info.precio, second)
	H.eq(data.minerLevels.Minibot, 1) H.eq(data.coins, 1e6 - first)
	H.eq(packets(player, mark)[1].robots.Minibot.upgrade, second, "refresca")
	local slots, slot = data.mine.Slots, W.RobotWork.slotCost(data)
	H.eq((W.request(player, "UpgradeMine", "Slots", { precio = slot })), true)
	H.eq((W.request(player, "UpgradeMine", "Slots", { precio = slot })), false)
	H.eq(data.mine.Slots, slots + 1, "un sitio, no dos") H.eq(data.coins, 1e6 - first - slot)
end)

H.case("un sitio más: el exacto y al precio que se vio, y sin decir el precio no se cobra", function()
	-- josemi, 25-12: con la ficha refrescada muy deprisa, dos toques cobraban 100 y 1.500.
	local W, player, data = setup({ userId = 9606 })
	data.coins = 1e6
	local slots, first = data.mine.Slots, W.RobotWork.slotCost(data)
	local seat = W.Formulas.mineSlots(data) + 1
	for kind in W.require("shared/Config/Mine").upgrades do
		for _, bad in { false, 1, "100", {}, { precio = "100" }, { precio = 0 / 0 }, { sitio = seat }, { precio = first - 1, sitio = seat } } do
			H.eq((W.request(player, "UpgradeMine", kind, bad or nil)), false, kind .. " sin el precio")
		end
		H.eq((W.request(player, "UpgradeMine", { id = kind })), false, kind .. " sin el precio, en un argumento")
	end
	H.eq(data.coins, 1e6, "ni una moneda") H.eq(data.mine.Slots, slots, "ni un sitio")
	-- Otro sitio que el siguiente: ya está comprado o aún no toca. No se cobra ni sale aviso.
	for _, wrong in { seat - 1, seat + 1, tostring(seat), 0 / 0 } do
		local ok, text, info = W.request(player, "UpgradeMine", "Slots", { precio = first, sitio = wrong })
		H.eq(ok, false) H.eq(text, nil, "sin aviso") H.eq(info.motivo, "repetida")
	end
	H.eq(data.coins, 1e6)
	-- El mismo toque dos veces, en el mismo instante: un cargo.
	local seen = { precio = first, sitio = seat }
	H.eq((W.request(player, "UpgradeMine", "Slots", seen)), true)
	local ok, _, info = W.request(player, "UpgradeMine", "Slots", seen)
	H.eq(ok, false) H.eq(info.motivo, "repetida")
	H.eq(data.mine.Slots, slots + 1, "un sitio, no dos") H.eq(data.coins, 1e6 - first, "un cargo")
	print(string.format("        un sitio, %d monedas; el siguiente, %d", first, W.RobotWork.slotCost(data)))
end)

H.case("el primer abono es el primero que da monedas, no el primer viaje", function()
	-- Codex, 25-12: 4 piedras de 0,2 son 0,8 monedas. Ese viaje no paga ni se anuncia; lo que sobra se guarda.
	local W, player, data = setup({ userId = 9605 })
	local stone = W.Fields[1].rocks[1]
	local mark, coins = H.mark(), data.coins
	W.Packs.state(data)
	W.Sales.deposit(player, data, stone, 0.2, 4, "Minibot:1")
	H.run(30)
	H.eq(W.Packs.total(data), 0, "la mochila ya se entregó")
	H.eq(#H.sent("RobotVenta", player, mark), 0, "sin monedas no hay venta que anunciar")
	H.eq(player:GetAttribute("RobotVendido"), 0) H.eq(data.coins, coins)
	H.near(data.silo.rest, 0.8 * W.Formulas.sellBonus(data) * W.Formulas.coinMultiplier(data), 1e-6, "los 0,8 se guardan")
	W.Sales.deposit(player, data, stone, 0.2, 4, "Minibot:1")
	H.run(100)
	local list = H.sent("RobotVenta", player, mark)
	H.eq(#list, 1, "el segundo ya suma una moneda")
	local sale = list[1][1] or list[1].args[1]
	H.eq(sale.primera, true) H.truthy(sale.paid >= 1) H.eq(data.coins, coins + sale.paid)
	H.eq(player:GetAttribute("RobotVendido"), sale.paid)
end)

H.case("de verdad: el Minibot recién comprado paga en su primera venta, y sin duplicar", function()
	local W, player, data = setup({ userId = 9606 })
	local price = W.Formulas.minerPrice(W.Miners.byId.Minibot, data)
	data.coins = price
	local mark = H.mark()
	H.eq((W.request(player, "BuyMiner", "Minibot", { precio = price })), true)
	H.eq(data.coins, 0)
	local at
	for i = 1, 60 do
		H.run(1)
		if #H.sent("RobotVenta", player, mark) > 0 then at = i break end
	end
	local first = H.sent("RobotVenta", player, mark)[1]
	first = first[1] or first.args[1]
	print(string.format("        primera venta: +%d a los %d s de comprarlo por %d", first.paid, at, price))
	H.truthy(at <= 25) H.truthy(first.paid >= 1) H.eq(first.primera, true) H.eq(data.coins, first.paid)
	H.run(600)
	local sum = 0
	for _, call in H.sent("RobotVenta", player, mark) do sum += (call[1] or call.args[1]).paid end
	H.eq(data.coins, sum, "lo cobrado es la suma de lo anunciado")
	H.eq(data.silo.autoSold, sum)
end)
H.case("Reintentar la compra de un robot no compra dos: la petición dice cuántos tenía", function()
	local W = H.server({})
	local player, data = W.join({ userId = 7990, position = H.Vector3.new(0, 5, 80) })
	data.coins, data.mine.Slots = 5000, 4
	local precio = W.Formulas.minerPrice(W.Formulas.minerDef("Minibot"), data)
	H.eq((W.request(player, "BuyMiner", "Minibot", { precio = precio, tengo = 0 })), true, "la primera")
	H.run(0.3)
	local ok, text, info = W.request(player, "BuyMiner", "Minibot", { precio = precio, tengo = 0 }) -- el reintento, con lo que se veía
	H.eq(ok, false) H.eq(text, nil, "sin aviso") H.eq(info.motivo, "repetida")
	H.eq(data.miners.Minibot, 1) H.eq(data.coins, 5000 - precio, "un cobro")
	H.run(0.3)
	H.eq((W.request(player, "BuyMiner", "Minibot", { precio = precio, tengo = 1 })), true, "queriendo, otro")
	H.run(0.3)
	H.eq((W.request(player, "BuyMiner", "Minibot", { precio = precio })), true, "quien no lo manda, como antes")
	H.eq(data.miners.Minibot, 3)
end)
H.case("Los que tenía son los que enseña la ficha de verdad: en la parcela, contigo y en el almacén", function()
	local W, player, data = setup({ userId = 7991 })
	data.coins, data.mine.Slots = 5000, 5
	data.miners.Minibot, data.followers.Minibot, data.stored.Minibot = 2, 1, 1
	local function ficha()
		H.run(0.3)
		local list = packets(player, 0)
		return list[#list].robots.Minibot
	end
	W.MS.pushState(player, true)
	local info = ficha()
	H.eq(info.count + info.stored, 3)
	H.eq((W.request(player, "BuyMiner", "Minibot", { precio = info.price, tengo = info.count + info.stored })), true)
	H.eq(data.miners.Minibot, 3)
	-- Si la ficha que se ve es vieja, no se cobra y llega la de ahora.
	local vieja, desde = info, H.mark()
	H.run(0.3)
	H.eq((W.request(player, "BuyMiner", "Minibot", { precio = vieja.price, tengo = vieja.count + vieja.stored })), false)
	H.truthy(#packets(player, desde) > 0, "la de ahora")
	info = ficha()
	H.eq(info.count + info.stored, 4)
	H.eq((W.request(player, "BuyMiner", "Minibot", { precio = info.price, tengo = info.count + info.stored })), true, "y con ella, sí")
end)

H.finish("Precio a la vista")
