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
