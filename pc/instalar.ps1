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
"Instalado en $destino"
