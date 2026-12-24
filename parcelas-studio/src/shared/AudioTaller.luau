-- Banco local de audio para pruebas de Studio. En servidores normales solo se usan los IDs autorizados.
local clips = {}
local RunService = game:GetService("RunService")
if RunService:IsStudio() and RunService:IsClient() then
    local provider = game:GetService("ContentProvider")
    local path = "rbxasset://sounds/drillverse_arte_2412/"
    local audios = {}
    local function prepare(i)
        local s=Instance.new("Sound")
        s.SoundId=path..string.format("%02d.mp3",i)
        s.Volume=0
        s.Parent=game:GetService("SoundService")
        audios[i]=s
    end
    for i=1,32 do prepare(i) end
    local done=false
    task.spawn(function()
        pcall(function() provider:PreloadAsync(audios) end)
        done=true
    end)
    local limit=os.clock()+1.25
    while not done and os.clock()<limit do task.wait() end
    for i,s in audios do
        if s.IsLoaded or provider:GetAssetFetchStatus(s.SoundId)==Enum.AssetFetchStatus.Success then clips[i]=s.SoundId end
        s:Destroy()
    end
end
return clips
