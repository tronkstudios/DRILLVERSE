"""Prueba las conexiones del panel y el último cambio de sonido sin abrir Studio."""
from pathlib import Path
import tempfile
import subprocess

root = Path(__file__).resolve().parents[2] / "studio/src/client/Controllers"
ui = (root / "Ui.lua").read_text(encoding="utf-8")
audio = (root / "AudioSettings.lua").read_text(encoding="utf-8")
stub = """
local Ui={}
local function object()
    local o={}
    function o:GetPropertyChangedSignal(key)
        local signal={}
        function signal:Connect(fn)
            o[key.."Changed"]=fn
            return {Disconnect=function() o[key.."Changed"]=nil end}
        end
        return signal
    end
    return o
end
local workspace=object()
local gui=object()
function gui:IsA(_) return true end
local state={music=0.6,sfx=0.3,muted=false}
local saveId,touched,dirty=0,false,false
local calls,clock,lastSave=0,0,0
local saved
local remote={}
function remote:InvokeServer(action,data)
    calls+=1
    assert(action=="save")
    if clock-lastSave<0.3 then return nil end
    lastSave=clock
    saved=data
    return true
end
local ReplicatedStorage={FindFirstChild=function() return remote end}
local pending={}
local task={
    delay=function(_,fn) table.insert(pending,fn) end,
    wait=function(dt) clock+=dt end,
}
"""
cases = """
local count=0
local close=Ui.onResize(gui,function() count+=1 end)
for i=1,4 do
    local prev=workspace.CurrentCamera
    workspace.CurrentCamera=object()
    workspace.CurrentCameraChanged()
    assert(not prev or not prev.ViewportSizeChanged)
    workspace.CurrentCamera.ViewportSizeChanged()
    gui.AbsoluteSizeChanged()
end
assert(count==13)
close()
assert(not workspace.CurrentCameraChanged and not gui.AbsoluteSizeChanged and not workspace.CurrentCamera.ViewportSizeChanged)
save()
state.muted=true
save(true)
for _,run in pending do run() end
assert(touched and not dirty and calls==2 and saved.muted)
print("Ajustes OK: cuatro cambios de cámara, cierre, volumen y reintento sin reenviar cambios antiguos")
"""
program = (stub + ui[ui.index("function Ui.onResize"):ui.index("-- Tamaño mínimo",ui.index("function Ui.onResize"))]
           + audio[audio.index("local function save("):audio.index("-- Sonido de muestra")] + cases)
if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "paneles.luau"
        path.write_text(program, encoding="utf-8")
        subprocess.run(["luau",str(path)],check=True)
