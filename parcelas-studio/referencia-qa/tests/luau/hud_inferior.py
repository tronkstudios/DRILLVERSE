"""Prueba las funciones reales de posición del HUD inferior con área útil variable, sin Studio."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2] / "studio/src/client/Controllers"


def section(module, start, stop):
    code = (root / (module + ".lua")).read_text(encoding="utf-8")
    a = code.index(start)
    return code[a:code.index(stop, a)]


def run():
    parts = ["""
local HotbarController = {}
local Hotbar = HotbarController
local UDim2 = {fromOffset = function(x,y) return {x=x, y=y} end,
    new = function(_,x,_,y) return {x=x, y=y} end}
local Vector2 = {new = function(x,y) return {X=x, Y=y} end}
local touch = false
local Enum = {ScrollingDirection={X=1,Y=2}}
local HudLayout = {profile=function() return {touch=touch} end, scale=function() return 1 end,
    joystickTop=function() return 320 end, menuOpen=function() return false end, windowOpen=function() return false end}
local player, order, slots = {Character={}}, {}, {}
local gui = {AbsoluteSize={}}
local bar = {Parent=gui, CanvasPosition=Vector2.new(0,0)}
local strip, stripScale, cards, Drops = {}, {}, {}, {ROLLS=3}
""",
        section("HotbarController", "local SLOT =", "local SPIN_SPEED"),
        section("HotbarController", "function HotbarController.metrics", "-- Copia solo"),
        section("DropsController", "local CARD_W,", "local HOLD,"),
        section("DropsController", "local function place()", "function DropsController.start"),
        section("RevealController", "local WIDTH,", "local HOLD ="),
        "local holder, scale, compact = {}, {}, false\n",
        section("RevealController", "local function place()", "local function visibility()").replace("function place()", "function revealPlace()"),
        """
local sizes = {{320,520},{360,640},{390,750},{430,880},{480,268},{568,260},
    {640,300},{740,310},{844,340},{900,380},{768,960},{1024,710},{1096,396},
    {1280,664},{1366,712},{1920,1024},{2560,1380},{3440,1350}}
local checks = 0
for n=1,9 do
    order[n]={}
    slots[n]={frame={},key={},name={}}
    for _,v in sizes do
        local x,y=v[1],v[2]
        gui.AbsoluteSize=Vector2.new(x,y)
        local m=Hotbar.metrics(x,y)
        for i,tool in order do tool.Parent = if i==n then player.Character else nil end
        arrange()
        place()
        revealPlace()
        local last=slots[n].frame
        assert(last.Size.x >= 44 and last.Size.y >= 44)
        assert(last.Position.x + last.Size.x - bar.CanvasPosition.X <= bar.Size.x)
        assert(last.Position.x >= bar.CanvasPosition.X)
        assert(bar.Size.x <= x and bar.Size.x <= m.available)
        assert(strip.Position.y <= bar.Position.y - bar.Size.y - 5)
        assert(holder.Position.y == strip.Position.y)
        local left=strip.Size.x/2 + GAP + CARD_H*1.16
        assert(left*stripScale.Scale - strip.Position.x <= m.prizeWidth/2+1)
        assert(strip.Size.x/2*stripScale.Scale + strip.Position.x <= m.prizeWidth/2)
        assert(WIDTH*scale.Scale <= m.prizeWidth)
        assert(m.prizes + math.max(HEIGHT*scale.Scale, CARD_H*stripScale.Scale) <= y/2, x.."x"..y)
        if y>x then
            touch = true
            arrange()
            assert(bar.Position.y + bar.Size.y <= 310)
            assert(bar.Position.x + bar.Size.x <= x - 254)
            assert(last.Position.y+last.Size.y-bar.CanvasPosition.Y <= bar.Size.y)
            assert(last.Position.y >= bar.CanvasPosition.Y)
            touch = false
            arrange()
        end
        checks+=1
    end
end
print(checks,"casos de tamaño y número de herramientas correctos")
"""]
    with tempfile.TemporaryDirectory() as tmp:
        script = Path(tmp) / "hud.luau"
        script.write_text("\n".join(parts), encoding="utf-8")
        subprocess.run(["luau", str(script)], check=True)


if __name__ == "__main__":
    run()
