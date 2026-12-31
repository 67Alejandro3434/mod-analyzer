# Vorlage fuer dist\online\start.ps1. build_portable.ps1 -Url ... setzt Adresse und Pruefsumme ein.
# Laedt den Mod Analyzer in einen eigenen Temp-Ordner, startet ihn und raeumt danach auf.
# Nur ASCII, damit Windows PowerShell die Datei ohne BOM richtig liest.
param([int]$Hours = 24, [switch]$NoMeow, [switch]$NoAdmin)
& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $url = 'https://raw.githubusercontent.com/67Alejandro3434/mod-analyzer/main/ModAnalyzer.zip'  # liegt dort in Teilen: .001, .002 ...
    $parts = 3
    $sha256 = '1F5AC717BCE1FAD0D8EA55D87C3A3645B2CF14300DFCDF6FCA750BF45936DB2E'
    if (-not [Environment]::Is64BitOperatingSystem) { Write-Host 'Der Mod Analyzer braucht Windows mit 64 Bit.' -ForegroundColor Red; return }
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
        $started = $true  # ab hier raeumt analyze.ps1 auf
        & powershell @call
    } catch {
        Write-Host "Start fehlgeschlagen: $($_.Exception.Message)" -ForegroundColor Red
    } finally {
        if (-not $started) { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
    }
}
