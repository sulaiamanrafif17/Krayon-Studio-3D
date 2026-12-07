param(
  [int]$Port = 8787,
  [switch]$NoBrowser
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path

$MimeTypes = @{
  '.html' = 'text/html; charset=utf-8'
  '.css'  = 'text/css; charset=utf-8'
  '.js'   = 'application/javascript; charset=utf-8'
  '.json' = 'application/json; charset=utf-8'
  '.png'  = 'image/png'
  '.jpg'  = 'image/jpeg'
  '.svg'  = 'image/svg+xml'
  '.ico'  = 'image/x-icon'
  '.mp4'  = 'video/mp4'
}

$Listener = $null
$Prefix = $null
for ($tryPort = $Port; $tryPort -lt ($Port + 25); $tryPort++) {
  $cand = New-Object System.Net.HttpListener
  $candPrefix = "http://localhost:$tryPort/"
  $cand.Prefixes.Add($candPrefix)
  try {
    $cand.Start()
    $Listener = $cand
    $Prefix = $candPrefix
    break
  } catch {
    try { $cand.Close() } catch {}
  }
}

if (-not $Listener) {
  throw "Tidak dapat menemukan port kosong mulai dari $Port."
}

Write-Host "=====================================================" -ForegroundColor Yellow
Write-Host "  Mesin Krayon Studio berjalan di $Prefix" -ForegroundColor Green
Write-Host "  Tekan Ctrl+C atau tutup jendela ini untuk berhenti." -ForegroundColor Gray
Write-Host "=====================================================" -ForegroundColor Yellow

if (-not $NoBrowser) {
  $BrowserCandidates = @(
    "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe",
    "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe",
    "$env:LocalAppData\BraveSoftware\Brave-Browser\Application\brave.exe",
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "$env:LocalAppData\Google\Chrome\Application\chrome.exe"
  )
  $FoundBrowser = $BrowserCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
  if ($FoundBrowser) {
    Start-Process $FoundBrowser $Prefix
  } else {
    Start-Process $Prefix
  }
}

try {
  while ($Listener.IsListening) {
    $Context = $Listener.GetContext()
    $ReqPath = $Context.Request.Url.AbsolutePath
    if ($ReqPath -eq '/') { $ReqPath = '/index.html' }
    $SafeRel = $ReqPath.TrimStart('/') -replace '\.\.', ''
    $FilePath = Join-Path $Root $SafeRel

    if ((Test-Path $FilePath -PathType Leaf)) {
      $Ext = [System.IO.Path]::GetExtension($FilePath).ToLowerInvariant()
      $ContentType = if ($MimeTypes.ContainsKey($Ext)) { $MimeTypes[$Ext] } else { 'application/octet-stream' }
      $Bytes = [System.IO.File]::ReadAllBytes($FilePath)
      $Context.Response.StatusCode = 200
      $Context.Response.ContentType = $ContentType
      $Context.Response.Headers.Add('Cache-Control', 'no-cache')
      $Context.Response.ContentLength64 = $Bytes.Length
      $Context.Response.OutputStream.Write($Bytes, 0, $Bytes.Length)
    } else {
      $Context.Response.StatusCode = 404
      $Msg = [System.Text.Encoding]::UTF8.GetBytes("404 Not Found: $ReqPath")
      $Context.Response.OutputStream.Write($Msg, 0, $Msg.Length)
    }
    $Context.Response.OutputStream.Close()
  }
} finally {
  $Listener.Stop()
  $Listener.Close()
}
