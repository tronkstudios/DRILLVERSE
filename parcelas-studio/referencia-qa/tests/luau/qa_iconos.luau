-- Fuerza la ruta sin atlas ni EditableImage y recorre dos veces toda la colección.
-- El doble de Roblox solo necesita clonar la jerarquía de Frames para esta prueba.
IS_A.Frame = { GuiObject = true }
function I:Clone()
    local copy = Instance.new(self.ClassName)
    copy.Name = self.Name
    for _, child in self:GetChildren() do
        child:Clone().Parent = copy
    end
    return copy
end
local world = H.world()
local icons = world.require("shared/Icons")
local art = world.require("shared/MineralSprites")
local slot = icons.art(nil)
local count = 0
for pass = 1, 2 do
    for key in art.cells do
        assert(icons.setArt(slot, key), key)
        assert(icons.setArt(slot, key))
        local visible, copies = 0, 0
        for _, child in slot:GetChildren() do
            if child:IsA("Frame") then
                copies += 1
                if child.Visible then
                    assert(child.Name == "Arte_" .. key and #child:GetChildren() > 0)
                    visible += 1
                end
            end
        end
        assert(visible == 1 and copies <= 3, key)
        count += 1
    end
end
assert(count == 160)
assert(not icons.setArt(slot, nil))
for _, child in slot:GetChildren() do
    assert(not child:IsA("Frame") or not child.Visible)
end
print(count, "cambios, un icono visible y como máximo tres copias por hueco")

-- Avisos con y sin permisos de EditableImage.
local pixels = world.require("shared/HudPixels")
local sprites = world.require("shared/IconSprites")
for _, key in { "noticeBag", "noticeGift", "noticeBell", "noticeWarning" } do
    assert(icons.has(key) and #pixels[key] == 40 * 40 * 4, key)
    local sprite = sprites[key]
    assert(#sprite.rows == 20)
    for _, row in sprite.rows do
        assert(#row == 20)
        for pos = 1, 20 do
            local letter = row:sub(pos, pos)
            assert(letter == "." or sprite.palette[letter], key)
        end
    end
    local icon = icons.new(nil, key)
    assert(icon:IsA("Frame") and #icon:GetChildren() > 5, key)
    icon:Destroy()
end
print("4 iconos de avisos con RGBA y alternativa local")

-- Iconos de hud3 y de Atlas4 (tools/iconos_generados.py): cada uno con su propio sprite de 24x24,
-- sin caer en el dibujo de otro (antes «close» salía como candado e «info» como estrella).
local own = {
    "close", "arrow", "route", "menu", "alert", "info", "level", "luck", "speed", "boost", "follow",
    "storage", "scrap", "vault", "megavein", "portal", "talk", "sound", "unlock", "zone", "tap", "comfort", "soundOff",
}
for _, key in own do
    local sprite = sprites[key]
    assert(sprite and #sprite.rows == 24, key)
    local opaque = 0
    for _, row in sprite.rows do
        assert(#row == 24, key)
        for pos = 1, 24 do
            local letter = row:sub(pos, pos)
            assert(letter == "." or sprite.palette[letter], key)
            if letter ~= "." then
                opaque += 1
            end
        end
    end
    assert(opaque > 24 * 24 * 0.25, key .. ": casi vacío")
    assert(icons.has(key), key)
    local icon = icons.new(nil, key)
    assert(icon:GetAttribute("Kind") == key, key)
    assert(icon:IsA("Frame") and #icon:GetChildren() > 5, key)
    icon:Destroy()
end
print(#own, "iconos de hud3 y Atlas4 con sprite propio")

-- Nombres en otra forma: «Coin» (tienda de taladros) y los alias en español.
for name, want in { Coin = "coin", sound_off = "soundOff", hablar = "talk", sonido = "sound", zona = "zone", tocar = "tap" } do
    local icon = icons.new(nil, name)
    assert(icon:GetAttribute("Kind") == want, name)
    icon:Destroy()
end
assert(icons.has("Coin") and not icons.has("noExiste"))
print("alias y mayúsculas resueltos")

-- Copia nítida de 128x128 (IconHD): base64(zstd(paleta + índices)) que abre EncodingService.
-- El doble no sabe zstd: devuelve una paleta (0 = transparente, 1 = opaco) y un cuadro con borde
-- transparente, y comprueba que recibe el texto del icono. Los datos REALES los descomprime y
-- comprueba `py tools/iconos_hd.py --check` y `py tools/iconos_entrantes.py --check`.
local hd = world.require("shared/IconHD")
assert(hd.size == 128 and hd.format == "zstd")
local function fakeEncoding(w, n)
    local encoding = w.service("EncodingService")
    function encoding:Base64Decode(input)
        assert(type(input) == "buffer" and buffer.len(input) > 40)
        return input
    end
    function encoding:DecompressBuffer(input, algorithm)
        assert(type(input) == "buffer" and algorithm == Enum.CompressionAlgorithm.Zstd)
        local raw = buffer.create(1024 + n * n)
        buffer.writeu32(raw, 4, 0xFF2040E0)
        for y = 4, n - 5 do
            buffer.fill(raw, 1024 + y * n + 4, 1, n - 8)
        end
        return raw
    end
end
fakeEncoding(world, hd.size)
local decoded = 0
for name, entry in hd.icons do
    assert(type(entry) == "string" and #entry > 100, name)
    local pixels = icons.hdPixels(name)
    assert(pixels and buffer.len(pixels) == hd.size * hd.size * 4, name)
    local n = hd.size
    for _, at in { 0, (n - 1) * 4, (n * (n - 1)) * 4, (n * n - 1) * 4 } do
        assert(buffer.readu8(pixels, at + 3) == 0, name .. ": esquina opaca")
    end
    local solid = 0
    for at = 3, buffer.len(pixels) - 1, 4 do
        if buffer.readu8(pixels, at) > 200 then
            solid += 1
        end
    end
    assert(solid > n * n * 0.2, name .. ": casi vacío")
    assert(icons.has(name), name)
    decoded += 1
end
assert(decoded >= 61 and icons.hdPixels("noExiste") == nil)
local fallbackIcon = icons.new(nil, "close")
assert(fallbackIcon:IsA("Frame") and fallbackIcon:GetAttribute("Kind") == "close")
fallbackIcon:Destroy()
print(decoded, "iconos nítidos de 128x128; sin EditableImage se usan los sprites")

-- Iconos entregados por Josemi (assets/icons/chatgpt, tools/iconos_entrantes.py → IconExtra).
-- normal: iconos nuevos con copia de 128x128 y sprite de respaldo. navidad: solo con NavidadActiva.
local extra = world.require("shared/IconExtra")
assert(extra.size == hd.size and extra.format == "zstd")
local function checkPixels(name, set)
    local pixels = icons.hdPixels(name, set)
    local n = extra.size
    assert(pixels and buffer.len(pixels) == n * n * 4, set .. "/" .. name)
    for _, at in { 0, (n - 1) * 4, (n * (n - 1)) * 4, (n * n - 1) * 4 } do
        assert(buffer.readu8(pixels, at + 3) == 0, set .. "/" .. name .. ": esquina opaca")
    end
end
local counted = { normal = 0, navidad = 0 }
for _, set in { "normal", "navidad" } do
    assert(#extra[set].order >= 1, set)
    for i, name in extra[set].order do
        assert(extra[set].icons[name], set .. "/" .. name)
        checkPixels(name, set)
        assert(table.find(extra[set].order, name) == i)
        counted[set] += 1
    end
end
for _, name in extra.normal.order do
    assert(icons.has(name) and sprites[name] and #sprites[name].rows == 24, name)
    local icon = icons.new(nil, name)
    assert(icon:GetAttribute("Kind") == name and icon:IsA("Frame") and #icon:GetChildren() > 5, name)
    icon:Destroy()
end
for _, name in extra.navidad.order do
    assert(icons.has(name), "navidad sin icono normal: " .. name)
end
assert(icons.hdPixels("noExiste", "navidad") == nil)
-- Sin EditableImage, en Navidad sale el icono de siempre (nunca un hueco).
world.service("ReplicatedStorage"):SetAttribute("NavidadActiva", true)
assert(icons.navidad())
local plain = icons.new(nil, extra.navidad.order[1])
assert(plain:IsA("Frame") and plain:GetAttribute("Navidad") == nil)
plain:Destroy()

-- Con EditableImage (doble): la versión navideña solo mientras dure la Navidad.
local world2 = H.world()
local writes = 0
world2.service("AssetService").CreateEditableImage = function(_, options)
    assert(options.Size.X == extra.size)
    return { WritePixelsBuffer = function(_, _, size, pixels)
        assert(buffer.len(pixels) == size.X * size.Y * 4)
        writes += 1
    end }
end
-- Los módulos ven los globales de su mundo (world2.G), no los de este archivo.
world2.G.Content = { fromObject = function(object) return { object = object } end }
world2.G.Vector2 = { zero = { X = 0, Y = 0 }, new = function(x, y) return { X = x, Y = y } end }
fakeEncoding(world2, extra.size)
local icons2 = world2.require("shared/Icons")
local name = extra.navidad.order[1]
local normalIcon = icons2.new(nil, name)
assert(normalIcon:IsA("ImageLabel") and normalIcon:GetAttribute("Navidad") == nil, "fuera de Navidad: normal")
world2.service("ReplicatedStorage"):SetAttribute("NavidadActiva", true)
local xmasIcon = icons2.new(nil, name)
assert(xmasIcon:IsA("ImageLabel") and xmasIcon:GetAttribute("Navidad") == true and xmasIcon:GetAttribute("Kind") == name)
assert(xmasIcon.ImageContent ~= normalIcon.ImageContent, "la navideña es otra imagen")
local again = icons2.new(nil, name)
assert(again.ImageContent == xmasIcon.ImageContent, "una imagen compartida por icono")
local onlyNormal
for _, key in extra.normal.order do
    if not extra.navidad.icons[key] then
        onlyNormal = key
        break
    end
end
local newIcon = icons2.new(nil, onlyNormal)
assert(newIcon:IsA("ImageLabel") and newIcon:GetAttribute("Navidad") == nil, "sin versión navideña: la normal")
-- Un icono nuevo con el nombre de un alias antiguo (rebirth era «star») usa su propio dibujo.
assert(icons.has("rebirth") and icons.new(nil, "rebirth"):GetAttribute("Kind") == (if extra.normal.icons.rebirth then "rebirth" else "star"))
print(counted.normal, "iconos nuevos y", counted.navidad, "navideños de IconExtra; la Navidad solo con NavidadActiva,", writes, "imágenes")

-- Ningún premio ni personaje sin dibujo (Shared/IconosTexto): todo lo que reparten las tablas.
local porTexto = world.require("shared/IconosTexto")
local shared = "shared/Config/"
local Enganche, Quests, LuckyBlock = world.require(shared .. "Enganche"), world.require(shared .. "Quests"), world.require(shared .. "LuckyBlock")
local premios = 0
local function con(name, what)
    assert(name and icons.has(name), "sin icono: " .. what)
    premios += 1
end
for _, reward in { { coins = 5 }, { tuercas = 5 }, { tickets = 1 }, { tickets = 2 }, { coins = 1, tuercas = 1 }, { crate = "Chatarra" }, Enganche.ALL_DONE } do
    con(porTexto.texto(Enganche.rewardText(reward)), Enganche.rewardText(reward))
end
for id in Quests.CRATES do
    con(porTexto.caja(id), id)
    con(porTexto.texto(Quests.CRATES[id].name), id)
end
for _, reward in { { robot = "x" }, { slot = 1 }, { tickets = 1 }, { tuercas = 1 }, { coins = 1 } } do
    con(porTexto.premio(reward), next(reward))
end
for _, prize in LuckyBlock.PRIZES do
    con(porTexto.texto(prize.name), prize.name)
end
for _, text in {
    "¡Misión del día!", "¡Las 3 misiones de hoy!", "¡Premio del día 3!", "¡Megaveta rota!", "¡Veta misteriosa!", "¡Nivel 4! Tu taladro pega un 6 % más",
    "¡Nuevo taladro: Barrena!", "¡Zona abierta: Pradera!", "¡Cofre escondido! +20 monedas", "¡Racha de 5! Valor x3", "¡Roca cargada! Valor x3",
    "+12 chatarra · +1 núcleo", "¡Trofeo nuevo: Seta! +5 % de daño", "¡Gran Hongo derrotado! +50 monedas", "¡Caja Fuerte vendida! +50 monedas",
    "¡Robot Dorado conseguido!", "¡Un hueco más para tus robots!", "¡Lluvia de meteoritos! Monedas x2 durante 30 segundos",
} do
    con(porTexto.texto(text), text)
end
con(porTexto.personaje("Bujia"), "cara de Bujía")
local sinCara = {}
for _, npc in Quests.NPCS do
    if not porTexto.personaje(npc.id) then
        table.insert(sinCara, npc.id)
    end
end
print(premios, "premios y avisos con su dibujo; personajes aún sin retrato:", table.concat(sinCara, ", "))

-- Un icono pintado antes de la Navidad se cambia solo al encenderla y vuelve al apagarla.
world2.service("ReplicatedStorage"):SetAttribute("NavidadActiva", false)
local vivo = icons2.new(Instance.new("Frame"), name)
local antes = vivo.ImageContent
assert(vivo:GetAttribute("Navidad") == nil)
world2.service("ReplicatedStorage"):SetAttribute("NavidadActiva", true)
assert(vivo:GetAttribute("Navidad") == true and vivo.ImageContent == xmasIcon.ImageContent, "el icono ya pintado se viste de Navidad")
world2.service("ReplicatedStorage"):SetAttribute("NavidadActiva", false)
assert(vivo:GetAttribute("Navidad") == nil and vivo.ImageContent == antes, "y vuelve al de siempre")
-- Los botones del HUD que llevaban capa blanca tienen todos su icono navideño.
for _, key in { "drill", "sell", "zone", "robot", "bag", "mine", "gem", "coin" } do
    assert(extra.navidad.icons[key], "botón del HUD sin adorno navideño: " .. key)
end
