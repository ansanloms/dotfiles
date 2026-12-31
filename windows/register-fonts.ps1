# ASCII only: Windows PowerShell 5.1 reads a UTF-8 file without BOM as ANSI
# (CP932 on Japanese Windows), which breaks string literals. Keep this file ASCII.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$fontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
$regKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'

if (-not (Test-Path $regKey)) {
    New-Item -Path $regKey -Force | Out-Null
}

$fonts = @(Get-ChildItem -Path $fontDir -File | Where-Object { $_.Name -like 'Moralerspace*.ttf' -or $_.Name -like 'SourceHanSansJP*.otf' })
if ($fonts.Count -eq 0) {
    throw "No Moralerspace*.ttf / SourceHanSansJP*.otf found in $fontDir"
}

# Registry value name suffix: TrueType for .ttf, OpenType for .otf.
$fonts | ForEach-Object {
    $suffix = if ($_.Extension -ieq '.otf') { 'OpenType' } else { 'TrueType' }
    New-ItemProperty -Path $regKey -Name "$($_.BaseName) ($suffix)" -Value $_.FullName -PropertyType String -Force | Out-Null
}
