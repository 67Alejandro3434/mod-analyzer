# Vorlage fuer dist\online\start.ps1. build_portable.ps1 -Url ... setzt Adresse und Pruefsumme ein.
# Laedt den Mod Analyzer in einen eigenen Temp-Ordner, startet ihn. Beim Schliessen loescht er sich wieder.
# Nur ASCII, damit Windows PowerShell die Datei ohne BOM richtig liest.
param([int]$Hours = 24, [switch]$NoMeow, [switch]$NoAdmin)
& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $url = 'https://raw.githubusercontent.com/67Alejandro3434/mod-analyzer/main/ModAnalyzer.zip'  # liegt dort in Teilen: .001, .002 ...
    $parts = 3
    $sha256 = 'EC0A2FC9A052DFFBB12CBF15D0B51CD3D56997287A99ECAA33829DFC979972A9'
    if (-not [Environment]::Is64BitOperatingSystem) { Write-Host 'Der Mod Analyzer braucht Windows mit 64 Bit.' -ForegroundColor Red; return }
    # Reste frueherer Starts entfernen. Ein noch benutzter Ordner laesst sich nicht umbenennen und bleibt.
    Get-ChildItem ([IO.Path]::GetTempPath()) -Directory -Filter 'modanalyzer-*' | Where-Object { $_.Name -match '^modanalyzer-[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}(-alt)?$' } | ForEach-Object {
        try {
            $old = $_.FullName
            if ($old -notlike '*-alt') { Rename-Item -LiteralPath $old -NewName "$($_.Name)-alt" -ErrorAction Stop; $old += '-alt' }
            Remove-Item -LiteralPath $old -Recurse -Force -ErrorAction Stop
        } catch { }
    }
    $dir = Join-Path ([IO.Path]::GetTempPath()) "modanalyzer-$([guid]::NewGuid())"
    New-Item -ItemType Directory $dir | Out-Null
    $started = $false
    try {
        Write-Host 'Mod Analyzer wird geladen (rund 19 MB) ...' -ForegroundColor Cyan
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $zip = Join-Path $dir 'ModAnalyzer.zip'
        $target = [IO.File]::Create($zip)
        try {
            foreach ($i in 1..$parts) {
                $part = Join-Path $dir 'part'
                Invoke-WebRequest -Uri ('{0}.{1:000}' -f $url, $i) -OutFile $part -UseBasicParsing
                $bytes = [IO.File]::ReadAllBytes($part)
                $target.Write($bytes, 0, $bytes.Length)
                Remove-Item -LiteralPath $part
            }
        } finally { $target.Close() }
        if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $sha256) {
            throw 'Die Pruefsumme stimmt nicht. Wurde gerade eine neue Version hochgeladen, in 10 Minuten noch einmal versuchen.'
        }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $dir)
        Remove-Item -LiteralPath $zip
        $call = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $dir 'ModAnalyzer\analyze.ps1'), '-Temporary', '-Hours', $Hours)
        if ($NoMeow) { $call += '-NoMeow' }
        if (-not $NoAdmin) { $call += '-Admin' }
        $started = $true  # ab hier raeumt das Fenster selbst auf
        & powershell @call
    } catch {
        Write-Host "Start fehlgeschlagen: $($_.Exception.Message)" -ForegroundColor Red
    } finally {
        if (-not $started) { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
    }
}
