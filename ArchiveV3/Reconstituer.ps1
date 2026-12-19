$ErrorActionPreference = 'Stop'
$zip = Join-Path $PSScriptRoot 'ZMBLAND_GRAPHICS_COMPLETE(1).zip'
if (Test-Path -LiteralPath $zip) { throw 'Le ZIP existe deja.' }
$tmp = "$zip.en_cours"
$output = [System.IO.File]::Open($tmp,[System.IO.FileMode]::CreateNew)
try {
  foreach ($n in 0..47) {
    $part = Join-Path $PSScriptRoot ('ZMBLAND_GRAPHICS_COMPLETE.zip.part{0:D3}' -f $n)
    $source = [System.IO.File]::OpenRead($part)
    try { $source.CopyTo($output) } finally { $source.Dispose() }
  }
} finally { $output.Dispose() }
if ((Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne '4c662923eff81cb89633c184432f6f7157d0c818c7446a126b74f7b3fd1a1f16') { throw 'Empreinte incorrecte.' }
[System.IO.File]::Move($tmp,$zip)
Write-Output "ZIP verifie $zip"
