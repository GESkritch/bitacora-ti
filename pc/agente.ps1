# Programa del PC: avisa al ESP que está encendido y suspende cuando él lo pide.
# El código de conexión se lee de clave.txt (junto a este archivo).
param([switch]$Simular)
$ErrorActionPreference = 'Stop'
$carpeta = Split-Path -Parent $MyInvocation.MyCommand.Path
$clave = (Get-Content "$carpeta\clave.txt" -Raw).Trim()
$nuevo = $false
$mutex = New-Object Threading.Mutex($true, 'Local\BitacoraPC', [ref]$nuevo)
if (-not $nuevo) { exit }

Add-Type -AssemblyName System.Windows.Forms
Add-Type -Namespace Bt -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
$hmac = New-Object Security.Cryptography.HMACSHA256
$hmac.Key = [Text.Encoding]::ASCII.GetBytes($clave)
function Firmar($t) { -join ($hmac.ComputeHash([Text.Encoding]::ASCII.GetBytes($t)) | ForEach-Object { $_.ToString('x2') }) }
function Anotar($t) {
  $log = "$carpeta\agente.log"
  if ((Test-Path $log) -and (Get-Item $log).Length -gt 100KB) { Remove-Item $log }
  Add-Content $log "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $t"
}

$udp = New-Object Net.Sockets.UdpClient(0)
$udp.EnableBroadcast = $true
$udp.Client.ReceiveTimeout = 1000
# Se avisa por cada red del PC: con una VPN, el envío general puede salir por la red equivocada.
function Destinos {
  foreach ($n in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
    if ($n.OperationalStatus -ne 'Up') { continue }
    foreach ($u in $n.GetIPProperties().UnicastAddresses) {
      if ($u.Address.AddressFamily -ne 'InterNetwork' -or [Net.IPAddress]::IsLoopback($u.Address)) { continue }
      $ip = $u.Address.GetAddressBytes(); $mascara = $u.IPv4Mask.GetAddressBytes()
      $todos = [byte[]](0..3 | ForEach-Object { $ip[$_] -bor (255 -bxor $mascara[$_]) })
      New-Object Net.IPEndPoint((New-Object Net.IPAddress(,$todos)), 47808)
    }
  }
}
$enviados = New-Object Collections.Generic.Queue[string]
$antes = Get-Date; $despierto = $null; $conectado = $false; $suspendido = [datetime]::MinValue
Anotar "inicio$(if ($Simular) { ' (simulado)' })"

while ($true) {
  try {
    $ahora = Get-Date
    # Un salto de tiempo significa que acaba de despertar. Windows lo volvería a suspender
    # a los 2 minutos si nadie toca el teclado, así que se le pide quedarse 15 minutos.
    if (($ahora - $antes).TotalSeconds -gt 20) {
      [void][Bt.Power]::SetThreadExecutionState([uint32]2147483649)
      $despierto = $ahora.AddMinutes(15); Anotar 'despertó'
    }
    if ($despierto -and $ahora -gt $despierto) { [void][Bt.Power]::SetThreadExecutionState([uint32]2147483648); $despierto = $null }
    $antes = $ahora

    $nonce = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds().ToString()
    $enviados.Enqueue($nonce); while ($enviados.Count -gt 5) { [void]$enviados.Dequeue() }
    $m = "pc|$nonce"
    $b = [Text.Encoding]::ASCII.GetBytes("$m|$(Firmar $m)")
    foreach ($d in Destinos) { try { [void]$udp.Send($b, $b.Length, $d) } catch {} }

    $origen = New-Object Net.IPEndPoint([Net.IPAddress]::Any, 0)
    $r = [Text.Encoding]::ASCII.GetString($udp.Receive([ref]$origen)) -split '\|'
    if ($r.Count -eq 3 -and $r[2] -ceq (Firmar "$($r[0])|$($r[1])") -and $enviados.Contains($r[1])) {
      if (-not $conectado) { $conectado = $true; Anotar "ESP en $($origen.Address)" }
      # El ESP repite la orden unos segundos: solo se atiende una vez.
      if ($r[0] -eq 'sleep' -and ((Get-Date) - $suspendido).TotalSeconds -gt 30) {
        $suspendido = Get-Date
        $enviados.Clear()
        [void][Bt.Power]::SetThreadExecutionState([uint32]2147483648); $despierto = $null
        Anotar 'orden de suspender'
        if (-not $Simular) { [void][Windows.Forms.Application]::SetSuspendState([Windows.Forms.PowerState]::Suspend, $false, $false); $suspendido = Get-Date }
      }
    }
    Start-Sleep -Seconds 3
  } catch [Net.Sockets.SocketException] {
    Start-Sleep -Seconds 3
  } catch {
    Anotar "error: $($_.Exception.Message)"; Start-Sleep -Seconds 10
  }
}
