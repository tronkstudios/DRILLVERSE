"""Comprueba los controles reales del taladro con dos dedos y cambios de entrada."""
from pathlib import Path
import subprocess
import tempfile

source = Path(__file__).resolve().parents[2] / "studio/src/client/Controllers/DrillController.lua"
stub = """
local function signal()
    return {Connect=function(self,f) self.fire=f end}
end
local UserInputService = {InputBegan=signal(),InputChanged=signal(),InputEnded=signal(),WindowFocusReleased=signal()}
local player = {CharacterRemoving=signal()}
local Vector2 = {new=function(x,y) return {X=x,Y=y} end}
local workspace = {CurrentCamera={ViewportSize=800}}
local Enum = {UserInputType={MouseButton1=1,Touch=2,MouseMovement=3},KeyCode={ButtonR2=12}}
local holding,pointer,selected,walking=false,nil,false,false
local pressId=0 -- cada pulsación nueva (el «no» de la mochila llena suena al momento)
local function releaseRock() selected=false end
local function stopApproach() walking=false end
"""
cases = """
bindControls()
local function input(kind,x,key)
    return {UserInputType=kind, KeyCode=key, Position=Vector2.new(x,50)}
end
local start,move,finish=UserInputService.InputBegan.fire,UserInputService.InputChanged.fire,UserInputService.InputEnded.fire
local joystick,rock,other=input(2,20),input(2,320),input(2,500)
start(joystick,true)
assert(not holding)
start(rock,false)
assert(pressId==1)
selected,walking=true,true
start(other,false)
move(joystick)
move(other)
move(input(3,999))
finish(other)
finish(joystick)
assert(holding and selected and walking and pointer.X==320)
rock.Position.X=325
move(rock)
assert(pointer.X==325)
finish(rock)
assert(not holding and not selected and not walking)
start(input(1,70),false)
move(input(3,82))
finish(rock)
assert(holding and pointer.X==82)
finish(input(1,82))
assert(not holding)
start(input(4,0,12),false)
finish(input(4,0,13))
assert(holding and pointer==400)
finish(input(4,0,12))
assert(not holding)
start(rock,false)
UserInputService.WindowFocusReleased.fire()
assert(not holding)
start(joystick,false)
player.CharacterRemoving.fire()
assert(not holding)
print("Taladro OK: joystick, dos dedos, ratón, mando, foco y reaparición")
"""
if __name__ == "__main__":
    text = source.read_text(encoding="utf-8")
    code = stub + text[text.index("local function bindControls()"):text.index("function DrillController.start()")] + cases
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "controles.luau"
        path.write_text(code, encoding="utf-8")
        subprocess.run(["luau", str(path)], check=True)
