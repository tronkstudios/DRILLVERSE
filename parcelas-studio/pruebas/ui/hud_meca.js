// node pruebas/ui/hud_meca.js : genera hud_meca.luau = hud_solapes.luau con el meca puesto (MI MECA, y PICAR al montar) y solo cuenta lo que toca a MecaMinaHud
const fs = require('fs'), H = __dirname; let t = fs.readFileSync(H + '/hud_solapes.luau', 'utf8').replace(/\r\n/g, '\n');
const r = (a, b) => { const n = t.split(a).length - 1; if (n !== 1) throw new Error(n + ' ' + a.slice(0, 70)); t = t.replace(a, () => b); };
r(`	local ok, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end)
	started[name] = ok
	if not ok then
		note(name .. ": " .. tostring(err))
	end`, `	started[name] = true
	task.spawn(function()
		local ok, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end)
		started[name] = ok
		if not ok then note(name .. ": " .. tostring(err)) end
	end)`);
r(`	start("Toasts", function() load("client/Controllers/Toasts").start() end)
	advance(1)`, `	start("Toasts", function() load("client/Controllers/Toasts").start() end)
	local mudo = setmetatable({}, { __index = function() return function() end end })
	for _, n in { "MecaMinaCamara", "MecaMinaPiloto", "MecaMinaCuerpo", "MecaMinaRocas" } do STUBS["client/Controllers/" .. n] = function() return mudo end end
	start("MecaMina", function()
		MECA = load("client/Controllers/MecaMinaController")
		MECA.start({ FireServer = function() end })
	end)
	advance(1)
	player:SetAttribute("MecaEquipado", 1)`);
// El botón de saltar y la zona del joystick, que la prueba del HUD no mide.
r(`local function hits(a, b, margin)`, `local soloHud = pieces
function pieces()
	local out = soloHud()
	if touchGui.Parent then
		for _, o in { jump, stick } do
			local x, y, w, h = real(o)
			table.insert(out, { name = "TouchGui/" .. o.Name, label = "", object = o, x = x, y = y, w = w, h = h })
		end
	end
	return out
end
local function hits(a, b, margin)`);
r(`			if hits(a, b) and not sameGui`, `			if (a.name:find("MecaMinaHud") or b.name:find("MecaMinaHud")) and hits(a, b) and not sameGui`);
r(`		if a.x < -1 or`, `		if a.name:find("MecaMinaHud") and (a.x < -1 or`);
r(`a.y + a.h > SCREEN.Y + 1 then`, `a.y + a.h > SCREEN.Y + 1) then`);
r(`	for _, st in STATES do
		if not st.touchOnly or screen.touch then`, `	for _, montado in { false, true } do MECA.estado({ mounted = montado, modo = "mina" })
	advance(1)
	if montado and screen.touch then
		local hay = false
		for _, p in pieces() do if p.name == "MecaMinaHud/Picar" then hay = true print("      PICAR " .. describe(p)) elseif p.name:find("MiMeca") or p.name:find("Jump") then print("      " .. describe(p)) end end
		check(screen.name .. ": se ve PICAR", hay)
	end
	for _, st in STATES do
		if not st.touchOnly or screen.touch then`);
r(`			st.off()
			advance(1)
		end
	end
end`, `			st.off()
			advance(1)
		end
	end
	end
end`);
r(`measure(screen.name .. " · " .. st.name)`, `measure(screen.name .. " · " .. (if montado then "montado · " else "") .. st.name)`);
r("Abilities = load(\"client/Combat/Abilities\")", "Abilities = { start = function() end } -- el combate está en pausa");
t = t.replace('note(name .. ": " .. tostring(err)) end', () => 'print("      " .. name .. ": " .. string.sub(tostring(err), 1, 300)) end');
t = t.replace('local function start(name, fn)', () => 'local MECA\nlocal function start(name, fn)');
// Al final, un resumen corto: pantalla, a pie o montado, y cada pareja que se pisa (con cuántos estados del HUD).
r('				total[c] = (total[c] or 0) + 1', '				local k = screen.name .. (if montado then " | montado | " else " | a pie | ") .. c\n				total[k] = (total[k] or 0) + 1');
t += '\nlocal claves = {}\nfor k in total do table.insert(claves, k) end\ntable.sort(claves)\nprint("RESUMEN")\nfor _, k in claves do print("  " .. total[k] .. " " .. string.gsub(k, "«[^»]*»", "")) end\n';
// Pantallas útiles muy bajas o estrechas (con la barra de Roblox quitada).
r('	{ name = "móvil vertical 360x800"', '	{ name = "bajo 480x220", size = Vector2.new(480, 220), touch = true },\n	{ name = "bajo 480x270", size = Vector2.new(480, 270), touch = true },\n	{ name = "bajo 568x244", size = Vector2.new(568, 244), touch = true },\n	{ name = "bajo 667x220", size = Vector2.new(667, 220), touch = true },\n	{ name = "vertical 320x480", size = Vector2.new(320, 480), touch = true },\n	{ name = "móvil vertical 360x800"');
fs.writeFileSync(H + '/hud_meca.luau', t);
