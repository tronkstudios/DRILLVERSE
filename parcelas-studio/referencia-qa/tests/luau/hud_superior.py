"""Comprueba el reparto de la fila superior con las funciones de HudLayout, sin abrir Studio."""
from pathlib import Path
import subprocess
import tempfile

source = Path(__file__).resolve().parents[2] / "studio/src/client/Controllers/HudLayout.lua"
stub = """
local GuiService = {TopbarInset = {Max = {X=0,Y=0}}}
local UserInputService = {}
local player = { GetAttribute=function() return false end }
local workspace = {CurrentCamera={}}
local Enum = { PreferredInput={Touch=1,KeyboardAndMouse=2,Gamepad=3} }
local Instance = {new=function() return {Fire=function() end} end}
local UDim2 = {new=function(_,x,_,y) return {x=x,y=y} end,
    fromOffset=function(x,y) return {x=x,y=y} end}
"""
cases = """
gui, scale, right, band = {}, {}, {}, {}
local count = 0
for _,width in {320,360,375,390,430,480,568,640,667,699,700,720,768,820,844,1024,1280,1366,1440,1920,2560} do
    for _,height in {320,375,480,560,667,720,960,1080} do
        for input=1,3 do
            for _,inset in {0,64} do
                local w = math.max(320,width-inset)
                workspace.CurrentCamera.ViewportSize = {X=width,Y=height}
                gui.AbsoluteSize={X=w,Y=height-58}
                UserInputService.PreferredInput=input
                place()
                local s=scale.Scale
                local half=HudLayout.bandWidth()*s/2
                local left=band.Position.x-half
                local last=band.Position.x+half
                assert(left >= MARGIN - 1 and last <= w - MARGIN + 1, width.."x"..height)
                if HudLayout.compact() then
                    assert(left >= MARGIN + MENU*s+GAP-1, "Menú "..width)
                end
                local edge=w+right.Position.x-HudLayout.cardWidth()*s
                if HudLayout.stacked then
                    assert(right.Position.y >= band.Position.y + 46*s+GAP-1)
                else
                    assert(last <= edge-GAP+1, "Objetivo "..width)
                end
                HudLayout.setToast(true,58*s)
                assert(HudLayout.toastCovers() == HudLayout.compact())
                assert(HudLayout.toastWidth() <= HudLayout.cardWidth())
                HudLayout.setToast(false,0)
                assert(not HudLayout.toastCovers())
                count+=1
            end
        end
    end
end
print(count, "combinaciones de ancho, alto, entrada y márgenes sin cruce de banda, Menú y objetivo")
"""
if __name__ == "__main__":
    text = source.read_text(encoding="utf-8")
    code = stub + text[text.index("local HudLayout ="):text.index("local function build()")] + cases
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp)/"top.luau"
        path.write_text(code, encoding="utf-8")
        subprocess.run(["luau",str(path)],check=True)
