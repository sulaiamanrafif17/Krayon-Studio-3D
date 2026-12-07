$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path

$html = [System.IO.File]::ReadAllText((Join-Path $Root 'index.html'), [System.Text.Encoding]::UTF8)
$css  = [System.IO.File]::ReadAllText((Join-Path $Root 'styles.css'), [System.Text.Encoding]::UTF8)

$jsFiles = @(
  'js\crayon-engine.js',
  'js\toy-blueprints.js',
  'js\stage-3d.js',
  'js\animator.js',
  'js\mp4-encoder.js',
  'js\ai-mode.js',
  'js\app.js'
)

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('(function () {')
[void]$sb.AppendLine('  "use strict";')

foreach ($rel in $jsFiles) {
  $src = [System.IO.File]::ReadAllText((Join-Path $Root $rel), [System.Text.Encoding]::UTF8)
  # Remove ES module import lines
  $src = [regex]::Replace($src, '(?m)^\s*import\s+.*?;\s*\r?\n?', '')
  # Strip leading "export " from declarations
  $src = [regex]::Replace($src, '(?m)^(\s*)export\s+(?=(const|let|var|function|async\s+function|class)\b)', '$1')
  [void]$sb.AppendLine("  // ===== $rel =====")
  [void]$sb.AppendLine($src)
}

[void]$sb.AppendLine('})();')
$bundleJs = $sb.ToString()

# Replace stylesheet link and module script tag with inline versions
$outHtml = $html.Replace('<link rel="stylesheet" href="styles.css" />', "<style>`n$css`n  </style>")
$outHtml = $outHtml.Replace('<script type="module" src="js/app.js"></script>', "<script>`n$bundleJs`n  </script>")

$outPath = Join-Path $Root 'Mesin-Krayon-Studio.html'
[System.IO.File]::WriteAllText($outPath, $outHtml, (New-Object System.Text.UTF8Encoding($false)))

$sizeKB = [Math]::Round((Get-Item $outPath).Length / 1024, 1)
Write-Host "Berhasil membuat file mandiri: $outPath ($sizeKB KB)" -ForegroundColor Green
