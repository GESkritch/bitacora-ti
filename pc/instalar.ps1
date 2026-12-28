# Copia el programa al PC, crea el código de conexión (si falta) y lo deja arrancando con Windows.
$destino = "$env:LOCALAPPDATA\BitacoraPC"
New-Item -ItemType Directory -Force $destino | Out-Null
Copy-Item "$PSScriptRoot\agente.ps1" $destino -Force
if (-not (Test-Path "$destino\clave.txt")) {
  $b = New-Object byte[] 16
  [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
  Set-Content "$destino\clave.txt" (-join ($b | ForEach-Object { $_.ToString('x2') })) -NoNewline
}
$orden = "conhost.exe --headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$destino\agente.ps1`""
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' BitacoraPC $orden
Start-Process conhost.exe -ArgumentList "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$destino\agente.ps1`""
# Sin "modo ausente": Suspender debe dormir el PC, no solo apagar la pantalla.
foreach ($v in '/setacvalueindex','/setdcvalueindex') { powercfg $v SCHEME_CURRENT 238c9fa8-0aad-41ed-83f4-97be242c8f20 25dfa149-5dd1-4736-b5ab-e8a37b5b8187 0 }
powercfg /setactive SCHEME_CURRENT
# Si el programa se cierra, se vuelve a abrir (si ya está abierto, la copia nueva termina sola).
$accion = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$destino\agente.ps1`""
$cada = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5)
$opciones = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName BitacoraPC -Action $accion -Trigger $cada -Settings $opciones -Force | Out-Null
# T3 Code debe abrirse al encender el PC para poder usarlo desde fuera.
$t3 = "$env:LOCALAPPDATA\Programs\t3code\T3 Code (Beta).exe"
if (Test-Path $t3) { Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' T3Code "`"$t3`"" }
"Instalado en $destino"
