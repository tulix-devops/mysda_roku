<#
  Streams the dev Roku's BrightScript console (port 8085) into -Out as it
  arrives, for up to -Seconds. Unlike roku-log.ps1 (which writes once at the
  end), a long capture loses nothing if it is stopped early.

  The file is opened ONCE with FileShare.ReadWrite and flushed per chunk.
  The first version called Add-Content per chunk; while another process
  (tail -f) had the file open, 39 writes failed with IOException and the
  lines were silently lost (T16, 2026-11-23).
#>
param([string]$Target = '192.168.0.106', [int]$Seconds = 1500, [Parameter(Mandatory)][string]$Out)
$fs = New-Object System.IO.FileStream($Out, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
$c = New-Object System.Net.Sockets.TcpClient
$c.Connect($Target, 8085)
$s = $c.GetStream()
$s.ReadTimeout = 1000
$buf = New-Object byte[] 65536
$end = (Get-Date).AddSeconds($Seconds)
try {
    # Read only when data is waiting: a blocking Read outlived -Seconds by
    # minutes in T16 (the deadline was only checked between reads).
    while ((Get-Date) -lt $end) {
        if (-not $c.Connected) { break }
        if ($s.DataAvailable) {
            $n = $s.Read($buf, 0, $buf.Length)
            if ($n -gt 0) { $fs.Write($buf, 0, $n); $fs.Flush() } else { break }
        } else {
            Start-Sleep -Milliseconds 200
        }
    }
} finally {
    $fs.Close()
    $c.Close()
}
