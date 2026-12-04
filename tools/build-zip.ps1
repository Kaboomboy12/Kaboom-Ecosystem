# Baut je Addon-Ordner (Ordner mit .toc) ein ZIP in dist\, ohne Notizen und Entwicklungsdateien.
$root = Split-Path -Parent $PSScriptRoot
New-Item -ItemType Directory -Force "$root\dist" | Out-Null
Get-ChildItem $root -Directory | ForEach-Object {
    $toc = Join-Path $_.FullName ($_.Name + ".toc")
    if (Test-Path $toc) {
        $line = Get-Content $toc | Where-Object { $_ -match '^## Version:' }
        $ver = ($line -replace '^## Version:\s*', '').Trim()
        $zip = "$root\dist\$($_.Name)-$ver.zip"
        Compress-Archive -Path $_.FullName -DestinationPath $zip -Force
        Write-Host "Fertig: $zip"
    }
}
