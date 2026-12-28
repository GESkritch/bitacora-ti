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
# Con el PC bloqueado, la pantalla se apaga a los 15 minutos (no al minuto, que parece suspensión).
foreach ($v in '/setacvalueindex','/setdcvalueindex') { powercfg $v SCHEME_CURRENT 7516b95f-f776-4464-8c53-06167f40cc99 8ec4b3a5-6868-48c2-be75-4f3044be88a7 900 }
powercfg /setactive SCHEME_CURRENT
"Instalado en $destino"
