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

-- Copia nítida de 64x64 (IconHD): cada icono se descodifica entero, con esquinas transparentes
-- y algo de dibujo opaco. Sin EditableImage (este doble) Icons sigue usando los sprites.
local hd = world.require("shared/IconHD")
local decoded = 0
for name in hd.icons do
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
print(decoded, "iconos nítidos de 64x64 descodificados; sin EditableImage se usan los sprites")
