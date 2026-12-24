"""Prueba las ventas y la animación del saldo con un reloj manual."""
from pathlib import Path
import tempfile
import subprocess

src = Path(__file__).resolve().parents[2] / "studio/src/client/Controllers/Juice.lua"
stub = """
local Juice={reduced=function() return false end}
local NumberFormat=tostring
local ROLL_TIME=0.6
local punch=function() end
local jobs, delayed={},{}
local task={
    spawn=function(f) table.insert(jobs,coroutine.create(f)) end,
    wait=coroutine.yield,
    delay=function(_,f) table.insert(delayed,f) end,
}
local time=0
local os={clock=function() return time end}
local balance={}
local box={Valor=balance}
function box:FindFirstChild(name) return self[name] end
function box:FindFirstAncestorOfClass() return {} end
local Instance={new=function()
    local o={}
    function o:SetAttribute(k,v) self[k]=v end
    function o:GetAttribute(k) return self[k] end
    return setmetatable(o,{__newindex=function(obj,k,v)
        if k=="Parent" then v[obj.Name]=obj end
        rawset(obj,k,v)
    end})
end}
local UDim2={fromOffset=function(x,y) return {x,y} end,new=function(...) return {...} end}
local Enum={Font={}}
local Color3={fromRGB=function() end}
"""
cases = """
Juice.coins(balance,box,0)
Juice.coins(balance,box,77)
assert(coroutine.resume(jobs[1]))
Juice.sold(box,17,true)
assert(box.ImporteVenta.Text=="+17" and box.ImporteVenta.Visible)
Juice.coins(balance,box,17)
time=1
assert(coroutine.resume(jobs[1]))
assert(balance.Text=="17","el recuento no debe deshacer la compra")
Juice.sold(box,8,true)
delayed[1]()
assert(box.ImporteVenta.Text=="+8" and box.ImporteVenta.Visible)
delayed[2]()
assert(not box.ImporteVenta.Visible and balance.Position[3]==0.5)
print("Saldo OK: compra durante el recuento y dos ventas seguidas en móvil")
"""
if __name__ == "__main__":
    text=src.read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as tmp:
        path=Path(tmp)/"saldo.luau"
        path.write_text(stub + text[text.index("local shown, rollId"):text.index("-- YA TE LLEGA")] + "\n" + cases,encoding="utf-8")
        subprocess.run(["luau",str(path)],check=True)
