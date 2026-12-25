# Convierte WAV a MP3 con el codificador de Windows (Media Foundation). Uso: a_mp3.ps1 -Origen a.wav -Destino a.mp3 [-Kbps 128]
param([string]$Origen,[string]$Destino,[int]$Kbps=128)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null=[Windows.Storage.StorageFile,Windows.Storage,ContentType=WindowsRuntime]
$null=[Windows.Storage.StorageFolder,Windows.Storage,ContentType=WindowsRuntime]
$null=[Windows.Media.Transcoding.MediaTranscoder,Windows.Media.Transcoding,ContentType=WindowsRuntime]
$null=[Windows.Media.MediaProperties.MediaEncodingProfile,Windows.Media.MediaProperties,ContentType=WindowsRuntime]
$m=[System.WindowsRuntimeSystemExtensions].GetMethods()
$op=($m|?{$_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'})[0]
$acP=($m|?{$_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncActionWithProgress`1'})[0]
function Esperar($o,$t){$k=$op.MakeGenericMethod($t).Invoke($null,@($o));$k.Wait();$k.Result}
$o=Esperar ([Windows.Storage.StorageFile]::GetFileFromPathAsync((Resolve-Path $Origen).Path)) ([Windows.Storage.StorageFile])
$carpeta=Esperar ([Windows.Storage.StorageFolder]::GetFolderFromPathAsync((Resolve-Path (Split-Path $Destino)).Path)) ([Windows.Storage.StorageFolder])
$d=Esperar ($carpeta.CreateFileAsync((Split-Path $Destino -Leaf),[Windows.Storage.CreationCollisionOption]::ReplaceExisting)) ([Windows.Storage.StorageFile])
$perfil=[Windows.Media.MediaProperties.MediaEncodingProfile]::CreateMp3([Windows.Media.MediaProperties.AudioEncodingQuality]::High)
$perfil.Audio.Bitrate=[uint32]($Kbps*1000)
$t=New-Object Windows.Media.Transcoding.MediaTranscoder
$r=Esperar ($t.PrepareFileTranscodeAsync($o,$d,$perfil)) ([Windows.Media.Transcoding.PrepareTranscodeResult])
if(-not $r.CanTranscode){throw "No se puede convertir: $($r.FailureReason)"}
$acP.MakeGenericMethod([double]).Invoke($null,@($r.TranscodeAsync())).Wait()
Get-Item $Destino | Select-Object Name,Length
