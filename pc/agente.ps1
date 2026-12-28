# Programa del PC: avisa al ESP que está encendido y suspende o apaga cuando él lo pide.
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

# El PC no se duerme solo (aunque la pantalla se apague): solo al pedir suspender o desde Windows.
function Despierto { [void][Bt.Power]::SetThreadExecutionState([uint32]2147483649) }
function Soltar { [void][Bt.Power]::SetThreadExecutionState([uint32]2147483648) }
Despierto

# Si Windows inicia la sesión solo (Autologon), se bloquea enseguida: los programas siguen funcionando.
$inicio = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon').AutoAdminLogon
if (-not $Simular -and $inicio -eq '1' -and [Environment]::TickCount -lt 300000) { rundll32.exe user32.dll,LockWorkStation }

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
$antes = Get-Date; $conectado = $false; $suspendido = [datetime]::MinValue
Anotar "inicio$(if ($Simular) { ' (simulado)' })"

while ($true) {
  try {
    $ahora = Get-Date
    # Un salto de tiempo significa que acaba de despertar.
    if (($ahora - $antes).TotalSeconds -gt 20) { Despierto; Anotar 'despertó' }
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
      if (($r[0] -eq 'sleep' -or $r[0] -eq 'off') -and ((Get-Date) - $suspendido).TotalSeconds -gt 30) {
        $suspendido = Get-Date
        $enviados.Clear()
        Soltar
        if ($r[0] -eq 'off') {
          Anotar 'orden de apagar'
          # /sg: al encender, Windows vuelve a entrar en la sesión (bloqueada) y abre los programas.
          if (-not $Simular) { shutdown.exe /sg /t 5 }
        } else {
        Anotar 'orden de suspender'
        if (-not $Simular) { [void][Windows.Forms.Application]::SetSuspendState([Windows.Forms.PowerState]::Suspend, $false, $false); $suspendido = Get-Date }
        Despierto
        }
      }
    }
    Start-Sleep -Seconds 3
  } catch [Net.Sockets.SocketException] {
    Start-Sleep -Seconds 3
  } catch {
    Anotar "error: $($_.Exception.Message)"; Start-Sleep -Seconds 10
  }
}
