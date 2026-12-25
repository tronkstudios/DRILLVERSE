// MECAS: el mismo recorrido, comprando mecas de mina (Mecha/MecaCatalogo) y picando con ellos.
//   node mecas.mjs <repo> <luau.exe> <salida.txt> [semillas] ; MECAS=no,ansioso,listo elige las políticas de compra.
//   ansioso = compra el siguiente meca en cuanto le llega; listo = solo si se amortiza antes de medio taladro.
// (25-12: adaptado a la versión sin Caja Fuerte; los robots cobran directamente.)
// Recorrido de 14 taladros y 12 zonas con el código real de parcelas-studio/src.
//   node recorrido.mjs <repo> <luau.exe> <salida.txt> [semillas=12] [taladros=ruta de otro Drills.luau]
// Base: tools/economia/partida.luau, con estos cambios (abajo, uno a uno):
//   * lo de los robots entra en la Caja Fuerte y lo cobra CajaFuerteService de verdad (viaje o a mano);
//   * compras de robots como en la tienda de hoy (hueco, relevo, nivel), con el techo de RobotWork;
//   * renacer está APAGADO en el juego (Config/Rebirth): se enciende solo aquí, y renace al abrir la
//     zona siguiente a las 4, 8 y 12 que pide;
//   * apunta golpes, tiempo y monedas por taladro.
import fs from "node:fs"; import path from "node:path"; import os from "node:os"; import {spawn} from "node:child_process";
const [repo,luau,out,seeds="12",drills]=process.argv.slice(2);
const src=path.join(repo,"parcelas-studio/src"), tmp=fs.mkdtempSync(path.join(os.tmpdir(),"recorrido-"));
const read=f=>fs.readFileSync(f,"utf8").replaceAll("\r\n","\n");
const long=t=>{let l=0;while(t.includes("]"+"=".repeat(l)+"]"))l++;const e="=".repeat(l);return `[${e}[\n${t}]${e}]`};
const rows=[];
const walk=(d,base,pre)=>{for(const f of fs.readdirSync(d,{withFileTypes:true})){const p=path.join(d,f.name);if(f.isDirectory())walk(p,base,pre);else if(/\.luau?$/.test(f.name)){const rel=pre+path.relative(base,p).replaceAll("\\","/").replace(/\.luau?$/,"");if(/(\/init|\.server|\.client)$/.test(rel))continue;rows.push(`["${rel}"] = ${long(read(drills&&rel==="shared/Config/Drills"?drills:p))},`)}}};
walk(path.join(src,"shared"),path.join(src,"shared"),"shared/");walk(path.join(src,"server/Server"),path.join(src,"server/Server"),"server/");
const pre="local SOURCES = {\n"+rows.join("\n")+"\n}\n"+read(path.join(repo,"tests/luau/qa_roblox.luau"));
let g=read(path.join(repo,"tools/economia/partida.luau"));
const sub=(a,b)=>{const n=g.split(a).length-1;if(n!==1)throw new Error(n+" veces: "+a.slice(0,70));g=g.replace(a,()=>b)};
sub("simulate(profile, i)","simulate(profile, CFG.seed)");
sub(`	local mineCarry = 0
`,`	local RobotWork = W.require("shared/RobotWork")
	local Caja = { isFull = function() return false end, sell = function() end } -- la Caja Fuerte ya no existe: los robots cobran al vender
	local CajaCfg = { state = function(d) d.cajaSim = d.cajaSim or { trips = 0 } return d.cajaSim end, total = function() return 0 end }
	-- AYUDANTE: robot especial desde la zona 2 que saca CFG.ayuda x TECHO (monedas/s en bruto).
	-- "dentro" = comparte el techo con los demás robots; "fuera" = se suma aparte. Gratis y sin averías.
	local ayudaRate = function() return 0 end
	if CFG.ayuda then
		local old = RobotWork.factor
		local function rawOf(d)
			RobotWork.factor = function() return 1 end
			local raw = 0
			for place, crew in RobotWork.crews(d, false) do raw += select(2, RobotWork.rate(d, place, crew)) end
			return raw
		end
		local new = function() return 1 end
		local function mio(d) return d.zones >= 2 and CFG.ayuda * RobotWork.cap(d) or 0 end
		new = function(d)
			if CFG.ayudaFuera then return old(d) end
			local raw = rawOf(d) + mio(d)
			RobotWork.factor = new
			if raw <= 0 then return 1 end
			local cap = RobotWork.cap(d)
			return cap * (1 - math.exp(-raw / cap)) / raw
		end
		RobotWork.factor = new
		ayudaRate = function(d) return mio(d) * (if CFG.ayudaFuera then 1 else new(d)) end
	end
	CajaCfg.state(data).mode = if CFG.modo == "caja" then "caja" else "vender"
	local mineCarry, per, now = {}, {}, nil
	local robotBudget, paybacks, compras = {}, {}, 0
	local function slot()
		local s = per[data.drill] or { t = 0, coins = 0, hits = 0, rocks = 0, robots = 0, viaje = 0 }
		per[data.drill] = s
		return s
	end
`);
sub(`			zoneIncome[z].coins += gained
`,`			zoneIncome[z].coins += gained
			slot().coins += gained
			if kind == "robots" then slot().robots += gained end
`);
sub(`		H.run(dt) -- el reloj`,`		slot().t += dt
		local beforeRun = data.coins
		H.run(dt) -- el reloj`);
{ const i=g.indexOf("		-- Robots de la mina mientras juegas"), j=g.indexOf("	local function request("); if(i<0||j<0)throw 1;
g=g.slice(0,i)+`		credit("robots", beforeRun) -- lo que hayan cobrado los robots en su viaje
		if CFG.ayuda and not Caja.isFull(data) then
			local def = RobotWork.pickRock(data.zones, rng:NextNumber())
			local coins = ayudaRate(data) * dt
			if coins > 0 then local b = data.coins; data.coins += coins * Formulas.coinMultiplier(data); credit("robots", b) end
		end
		if next(data.miners) and CFG.modo ~= "sin" and not Caja.isFull(data) then
			for place, crew in RobotWork.crews(data, false) do
				local perSecond, _, boost = RobotWork.rate(data, place, crew)
				local carry = (mineCarry[place] or 0) + perSecond * dt
				while carry >= 1 do
					carry -= 1
					local def = RobotWork.pickRock(RobotWork.zoneOf(data, place), rng:NextNumber())
					local _, value = Formulas.mineRock(data, def)
					local b = data.coins; data.coins += value * (boost or 1) * RobotWork.ORES_PER_ROCK * Formulas.coinMultiplier(data); credit("robots", b)
				end
				mineCarry[place] = carry
			end
		end
	end
`+g.slice(j); }
sub("	math.randomseed(seed)\n","	math.randomseed(seed)\n	for _ = 1, seed * 37 do Random.new() end -- otra suerte de cápsulas en cada partida\n");
sub("if CFG.rebirth and (Rebirth.ready(data)) then","if CFG.rebirth and (data.zones > Rebirth.goal(Rebirth.state(data).count + 1) or data.drill == #Drills) then");
sub("	LuckyBlock.ENABLED = CFG.lucky ~= false","	if CFG.rebirth then Rebirth.ENABLED = true end -- en el juego está apagado: esto es una hipótesis\n	LuckyBlock.ENABLED = CFG.lucky ~= false");
// Compras de robots como en la tienda de hoy: hueco libre, hueco nuevo + robot, relevo del que menos
// saca (guardándolo) y mejoras de nivel; lo que rinde se mide con el techo de RobotWork incluido.
{ const i=g.indexOf("			-- 3) Robots de la tienda y mina"), j=g.indexOf("	local function sell()"); if(i<0||j<0)throw 2;
g=g.slice(0,i)+`			if data.drill >= 2 and CFG.modo ~= "sin" then
				local slots = Formulas.mineSlots(data)
				-- Gratis: los guardados salen a trabajar si cabe alguno o si sacan más («Relevo»).
				for id, n in table.clone(data.stored) do
					if n > 0 and Miners.byId[id] then
						local worst = nil
						if Formulas.minerCount(data) >= slots then worst = RobotWork.weakest(data, id) end
						if worst or Formulas.minerCount(data) < slots then
							data.stored[id] -= 1
							if worst then RobotWork.relieve(data, worst, id) else data.miners[id] = (data.miners[id] or 0) + 1 end
						end
					end
				end
				local before = Enganche.mineRate(data)
				local function trialOf(change)
					local d = table.clone(data)
					d.miners, d.stored, d.mine, d.minerLevels = table.clone(data.miners), table.clone(data.stored), table.clone(data.mine), table.clone(data.minerLevels or {})
					change(d)
					return Enganche.mineRate(d) - before
				end
				local options = {}
				local function option(cost, change, act)
					if cost and cost <= data.coins then
						local gain = trialOf(change)
						local payback = gain > 0 and cost / gain or math.huge
						local ok
						if CFG.fan then
							ok = gain > 0 and (robotBudget[data.drill] or 0) + cost <= (price or 0) * 0.3
						else
							ok = if profile.smart then payback < remaining * 0.5 or not price else gain > 0 and data.coins - cost >= cost
						end
						if CFG.aviso and payback > CFG.aviso * 60 then ok = false end -- hace caso al aviso de la tienda
						paybacks[data.drill] = math.min(paybacks[data.drill] or math.huge, payback / 60)
						if ok then table.insert(options, { cost = cost, payback = payback, act = act }) end
					end
				end
				local free = Formulas.minerCount(data) < slots
				local slotCost = RobotWork.slotCost(data)
				for _, def in Miners.list do
					if Formulas.minerForSale(data, def) and (profile.smart or def.zone == data.zones) then
						local cost = Formulas.minerPrice(def, data)
						local function add(d) d.miners[def.id] = (d.miners[def.id] or 0) + 1 end
						local function buy() return request("BuyMiner", def.id, "robots") end
						if free then
							option(cost, add, buy)
						else
							if slotCost then
								option(cost + slotCost, add, function() return request("UpgradeMine", "Slots", "mina") and buy() end)
							end
							local worst = RobotWork.weakest(data, def.id)
							if worst then
								option(cost, function(d) RobotWork.relieve(d, worst, def.id) end, buy) -- GameService hace el relevo
							end
						end
					end
				end
				for id, n in data.miners do
					if n > 0 then
						local cost = RobotWork.upgradeCost(data, id)
						local function up(d) d.minerLevels[id] = (d.minerLevels[id] or 0) + 1 end
						option(cost, up, function() data.minerLevels = data.minerLevels or {}; up(data); data.coins -= cost; spent.robots += cost return true end)
					end
				end
				table.sort(options, function(a, b) return a.payback < b.payback end)
				if options[1] then
					robotBudget[data.drill] = (robotBudget[data.drill] or 0) + options[1].cost
					if options[1].act() then
						ev.first_robots = ev.first_robots or t
						compras += 1
						bought = true
					end
				end
			end
		end
	end

`+g.slice(j); }
sub(" + Enganche.mineRate(d)",` + (if CFG.modo == "sin" then 0 else Enganche.mineRate(d))`);
sub(`		credit("venta", before)
		if not ev.firstSale`,`		credit("venta", before)
		slot().viaje += profile.trip
		if CFG.modo == "caja" and CajaCfg.total(data) > 0 then
			before = data.coins
			H.run(0.3); t += 0.3
			Caja.sell(player)
			credit("robots", before)
		end
		if not ev.firstSale`);
sub(`		shopping()
		return beforeSales`,`		shopping()
		return beforeSales`);
sub(`		advance(hits / Formulas.hitsPerSecond(data) + profile.walk)
		local rock = W.rock(`,`		slot().hits += hits; slot().rocks += 1
		advance(hits / Formulas.hitsPerSecond(data) + profile.walk)
		local rock = W.rock(`);
sub(`		avisos = avisos, treasureCoins`,`		per = per, paybacks = paybacks, compras = compras, robotLista = Formulas.minerCount(data), viajes = CajaCfg.state(data).trips, avisos = avisos, treasureCoins`);
sub(`		for z, v in r.perZone do`,`		for n, s in r.per do
			table.insert(parts, string.format("d%d=%.1f/%.0f/%.3f/%.4f/%.1f", n, s.t, s.coins, s.hits / math.max(s.rocks, 1), s.robots / math.max(s.coins, 1), s.viaje))
		end
		for n, m in r.paybacks do if m < math.huge then table.insert(parts, string.format("pb%d=%.1f", n, m)) end end
		table.insert(parts, string.format("compras_robot=%d robots_fin=%d", r.compras, r.robotLista))
		table.insert(parts, "viajes=" .. r.viajes)
		for z, v in r.perZone do`);
sub("	local W = H.server({ realMissions = true","	SIM_MECAS = CFG.mecas\n	local W = H.server({ realMissions = true");
sub(`		local total, value, seconds = 0, 0, 0
		for _, def in field.rocks do
			total += def.weight
			value += def.value * def.weight
			seconds += (math.ceil(def.hp / power) / hps) * def.weight
		end
		value, seconds = value / total, seconds / total + profile.walk`,`		local total, value, seconds = 0, 0, 0
		local meca = MC.LISTA[d.simMeca or 0]
		for _, def in field.rocks do
			total += def.weight
			value += def.value * def.weight
			seconds += (if meca then math.ceil(def.hp / MC.golpe(meca.id, power, hps)) / MC.RITMO else math.ceil(def.hp / power) / hps) * def.weight
		end
		value, seconds = value / total * (meca and meca.mineral or 1), seconds / total + profile.walk * WALK(meca)`);
sub(`	local M = W.Missions
`,`	local M = W.Missions
	local MC = W.require("shared/Mecha/MecaCatalogo")
	-- Andar: la mitad del rato entre rocas es correr (va con el paso del meca) y la otra mitad apuntar y
	-- colocarse, que con más alcance baja un tercio.
	local function WALK(meca) return if meca then 0.5 / meca.paso + 0.5 * 0.67 else 1 end
`);
sub(`		local hits = math.ceil(def.hp / Formulas.power(data))
`,`		local meca = MC.LISTA[data.simMeca or 0]
		local hits = math.ceil(def.hp / (if meca then MC.golpe(meca.id, Formulas.power(data), Formulas.hitsPerSecond(data)) else Formulas.power(data)))
`);
sub("		advance(hits / Formulas.hitsPerSecond(data) + profile.walk)\n		local rock = W.rock(","		advance(hits / (if meca then MC.RITMO else Formulas.hitsPerSecond(data)) + profile.walk * WALK(meca))\n		local rock = W.rock(");
sub("		W.GS.collect(player, data, rock, brokenDef, value)\n		rock:Destroy()","		W.GS.collect(player, data, rock, brokenDef, value * (meca and meca.mineral or 1))\n		rock:Destroy()");
sub(`			local price = nextPrice()
`,`			local price = nextPrice()
			-- 0) El siguiente meca.
			local nxt = SIM_MECAS and SIM_MECAS ~= "no" and MC.siguiente(data.simMeca or 0)
			if nxt and data.coins >= nxt.precio then
				local ok = SIM_MECAS == "ansioso"
				if not ok then
					local before = income(data)
					local trial = table.clone(data); trial.simMeca = nxt.id
					local gain = income(trial) - before
					local remaining = price and math.max(price - data.coins, 0) / math.max(before, 1e-9) or math.huge
					ok = gain > 0 and (nxt.precio / gain < math.max(remaining, 600) or not price)
				end
				if ok then
					data.coins -= nxt.precio
					data.simMeca = nxt.id
					spent.mecas = (spent.mecas or 0) + nxt.precio
					ev["meca" .. nxt.id .. "_"] = t
					advance(profile.shop)
					bought = true
					continue
				end
			end
`);
const jobs=[]; const N=+seeds;
// AVISOS=0,60,120: en vez de la tanda completa, solo quien compra todo lo que puede, haciendo caso al
// aviso «casi no da monedas» de la tienda con ese límite en minutos (0 = no compra; 1e9 = sin aviso).
const avisos=(process.env.AVISOS||"").split(",").filter(Boolean).map(Number);
for(let s=1;s<=N;s++)for(const aviso of avisos){jobs.push({modo:"vender",perfil:"nuevo",s,horas:48,aviso});jobs.push({modo:"vender",perfil:"medio",s,horas:32,fan:true,aviso})}
// AYUDANTES=dentro:0.25,fuera:0.25: medio y nuevo vendiendo solos, con y sin ese ayudante.
const ayudantes=(process.env.AYUDANTES||"").split(",").filter(Boolean);
for(let s=1;s<=N;s++)for(const a of ayudantes){const [w,x]=a.split(":");for(const perfil of ["medio","nuevo"])jobs.push({modo:"vender",perfil,s,horas:perfil==="nuevo"?48:32,aviso:120,ayuda:+x,ayudaFuera:w==="fuera",nota:a})}
const politicas=(process.env.MECAS||"no,ansioso,listo").split(",");
for(let s=1;s<=N;s++)for(const mecas of politicas)for(const perfil of ["medio","nuevo"])jobs.push({modo:"vender",perfil,s,horas:perfil==="nuevo"?40:32,mecas,nota:mecas});
if(false)for(let s=1;s<=N;s++){
 for(const modo of ["vender","caja","sin"])jobs.push({modo,perfil:"medio",s,horas:32});
 for(const modo of ["vender","caja"])jobs.push({modo,perfil:"nuevo",s,horas:40});

 if(s<=4)jobs.push({modo:"vender",perfil:"medio",s,horas:24,renacer:true});
 jobs.push({modo:"vender",perfil:"medio",s,horas:32,fan:true});
 jobs.push({modo:"vender",perfil:"malasuerte",s,horas:32});
}
fs.writeFileSync(out,"");let i=0,bad=0;
const next=()=>{const j=jobs[i++];if(!j)return;const f=path.join(tmp,`p${i}.luau`);
 fs.writeFileSync(f,`${pre}\nSIM_CFG={runs=1,hours=${j.horas},only="${j.perfil}",lucky=true,modo="${j.modo}",seed=${j.s},rebirth=${!!j.renacer},fan=${!!j.fan},mecas=${j.mecas?`"${j.mecas}"`:"nil"},aviso=${j.aviso??"nil"},ayuda=${j.ayuda||"nil"},ayudaFuera=${!!j.ayudaFuera}}\n${g}`);
 const p=spawn(luau,[f]);let o="",e="";p.stdout.on("data",d=>o+=d);p.stderr.on("data",d=>e+=d);
 p.on("close",()=>{fs.rmSync(f);const l=o.split("\n").find(l=>l.startsWith("SIM "));if(!l){bad++;console.log("FALLA",JSON.stringify(j),(o+e).slice(-700))}else fs.appendFileSync(out,`modo=${j.modo} semilla=${j.s} renacer=${+!!j.renacer} fan=${+!!j.fan} aviso=${j.aviso??"-"} ayudante=${j.nota??"-"} ${l.slice(4)}\n`);next()});return true};
for(let k=0;k<Math.min(6,Math.max(2,os.cpus().length-2));k++)next();
process.on("exit",()=>{fs.rmSync(tmp,{recursive:true,force:true});console.log("partidas",jobs.length,"fallan",bad)});
