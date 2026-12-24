-- Copia studio/src (servido por servir_src.py en localhost:34901) a la COPIA local abierta en Studio.
-- Ejecutar con execute_luau en el modelo Edit, nunca en el place original. No borra nada.
local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local BASE = "http://localhost:34901/"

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
			local nextOne = parent:FindFirstChild(segs[k])
			if not nextOne then
				nextOne = Instance.new("Folder")
				nextOne.Name = segs[k]
				nextOne.Parent = parent
			end
			parent = nextOne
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
			ScriptEditorService:UpdateSourceAsync(target, function()
				return source
			end)
			if target.Source ~= source then
				error("no coincide tras escribir")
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
return "nuevos: " .. table.concat(new, ", ") .. "\ncambiados: " .. table.concat(changed, ", ")
	.. "\niguales: " .. same .. "\nfallos: " .. table.concat(fails, "\n")
