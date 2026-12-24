-- Todo en una pasada, en la COPIA local abierta en Studio (execute_luau, modelo Edit; nunca el original):
-- copia studio/src desde servir_src.py, renueva la caché de módulos y hornea el modo parcelas (ParcelasHorno: parcelas, plaza y gachapón).
local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local wasOn = HttpService.HttpEnabled
HttpService.HttpEnabled = true
local BASE = "http://localhost:34902/"
local function get(file)
	local parts = {}
	for seg in string.gmatch(file, "[^/]+") do
		table.insert(parts, HttpService:UrlEncode(seg))
	end
	return (HttpService:GetAsync(BASE .. table.concat(parts, "/"), true):gsub("\r\n", "\n"))
end
local man = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "manifest.json", true))
local new, changed, fails, same = {}, {}, {}, 0
for i, e in man.entries do
	local ok, err = pcall(function()
		local segs = string.split(e.path, "/")
		local parent = game:GetService(segs[1])
		for k = 2, #segs - 1 do
			local n = parent:FindFirstChild(segs[k])
			if not n then
				n = Instance.new("Folder")
				n.Name = segs[k]
				n.Parent = parent
			end
			parent = n
		end
		local name = segs[#segs]
		local target = parent:FindFirstChild(name)
		if target and target.ClassName ~= e.class then
			error("clase " .. target.ClassName)
		end
		local source = get(e.file)
		local isNew = target == nil
		if isNew then
			target = Instance.new(e.class)
			target.Name = name
			target.Parent = parent
		end
		if target.Source ~= source then
			SES:UpdateSourceAsync(target, function()
				return source
			end)
			if target.Source ~= source then
				error("no coincide")
			end
			table.insert(if isNew then new else changed, name)
		else
			same += 1
		end
	end)
	if not ok then
		table.insert(fails, e.path .. ": " .. tostring(err))
	end
	if i % 10 == 0 then
		task.wait()
	end
end
HttpService.HttpEnabled = wasOn
local RS, SS = game.ReplicatedStorage, game.ServerScriptService
local shared = RS.Shared
local copy = shared:Clone()
shared:Destroy()
copy.Parent = RS
local services = SS.Server.Services
local parent = services.Parent
local copy2 = services:Clone()
services:Destroy()
copy2.Parent = parent
task.wait()
local ok, rep = pcall(function()
	local out = table.concat(require(SS.Server.Services.ParcelasHorno).run() or {}, "\n")
	return out .. "\n-- detalle\n" .. table.concat(require(SS.Server.Services.DetalleHorno).run() or {}, "\n")
end)
return "nuevos: " .. table.concat(new, ", ") .. "\ncambiados: " .. table.concat(changed, ", ") .. "\niguales: " .. same
	.. "\nfallos: " .. table.concat(fails, "\n") .. "\nconstruir: " .. tostring(ok) .. " " .. tostring(rep)
