"""Prueba la cola real de Toasts con reloj manual y movimiento reducido, sin Studio."""
from pathlib import Path
import subprocess
import tempfile

source = Path(__file__).resolve().parents[2] / "studio/src/client/Controllers/Toasts.lua"
stub = """
local function noop() end
local function vec(x,y) return {X=x,Y=y} end
local UDim2 = {new=noop,fromOffset=vec,fromScale=vec}
local UDim = {new=noop}
local Vector2 = {new=vec}
local Color3 = {fromRGB=noop}
local Enum = setmetatable({}, {__index=function() return {} end})
local now, menu, room = 0, false, 960
local os = {clock=function() return now end}
local timers = {}
local task = {delay=function(dt, f) table.insert(timers,{at=now+dt,run=f}) end}
local function advance(dt)
    now += dt
    local old = timers
    timers = {}
    for _, job in old do
        if job.at <= now then job.run() else table.insert(timers,job) end
    end
end
local rotate
local workspace = {CurrentCamera={GetPropertyChangedSignal=function()
    return {Connect=function(_,f) rotate=f end}
end}}
task.defer=function(f) f() end
local Players = {}
local TextService = {GetTextSize=function() return vec(100,19) end}
local Juice = {reduced=function() return true end}
local drawn
local Icons = {new=function(_,name) drawn=name end}
local IconosTexto = {texto=function(text) return if text:find("tuercas") then "nutPile" else nil end}
local function make(_,parent,props)
    props.Parent=parent
    props.AbsolutePosition=vec(0,100)
    props.Destroy=noop
    props.GetPropertyChangedSignal=function() return {Connect=noop} end
    props.FindFirstAncestorWhichIsA=function() return {AbsoluteSize=vec(room,600)} end
    return props
end
local Ui={make=make}
local lane={}
local HudLayout={scale=function() return 1 end, menuOpen=function() return menu end,
    toastWidth=function() return if room<600 then 240 else 300 end,
    toastLane=function() return lane end, setToast=noop, compact=function() return room < 600 end,
    Changed={Connect=noop},columnLimit=function() return 500 end}
"""
cases = """
Toasts.show("¡Mochila llena! Ve a un puesto de VENDER")
assert(drawn=="noticeBag")
room=317
rotate()
assert(shown.frame.Size.X == 240)
room=960
rotate()
assert(shown.frame.Size.X == 300)
Toasts.show("¡Mochila llena! Ve a un puesto de VENDER")
assert(shown.badge.Text=="x2" and shown.badge.Visible)
Toasts.show("+5 monedas")
Toasts.show("+7 monedas")
assert(#queue==2, "No mezclar importes")
advance(5)
assert(drawn=="noticeGift" and #queue==1)
Toasts.show("⚠️ No se pudo guardar: inténtalo otra vez")
assert(drawn=="noticeWarning", "Prioridad de error")
Toasts.show("Compra confirmada")
advance(12)
assert(shown.text=="Compra confirmada" and #queue==0, "La compra no caduca")
advance(8)
Toasts.show("Mensaje")
assert(drawn=="noticeBell")
menu=true
onLayout()
advance(15)
assert(shown and not holder.Visible)
menu=false
onLayout()
assert(holder.Visible)
advance(8)
assert(not shown)
for _,message in {"Acércate al mecha", "No se pudo guardar", "El viaje ha fallado", "Falta poner el id"} do
    Toasts.show(message)
    assert(drawn=="noticeWarning",message)
    advance(8)
end
Toasts.show("Anuncio")
Toasts.show("Compra de 5")
Toasts.show("Compra de 7")
Toasts.show("Nivel 2")
Toasts.show("Nivel 3")
advance(1)
Toasts.show("Nivel 3")
assert(#queue==4 and queue[4].count==2 and queue[4].at==os.clock())
print("Avisos OK: 4 iconos, prioridad, contador, importes, compras y pausa")
"""
if __name__ == "__main__":
    text = source.read_text(encoding="utf-8")
    code = stub + text[text.index("local player ="):text.rindex("return Toasts")] + cases
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "avisos.luau"
        path.write_text(code, encoding="utf-8")
        subprocess.run(["luau", str(path)], check=True)
