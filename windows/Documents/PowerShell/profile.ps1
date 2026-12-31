$Env:LANG = "ja"
$Env:EDITOR = "nvim"
$Env:LESSCHARSET = "UTF-8"
$Env:RIPGREP_CONFIG_PATH = (Join-Path $Env:userprofile "\.ripgreprc")

Set-PSReadLineKeyHandler -Key Tab -Function Complete

Invoke-Expression (&starship init powershell)

Set-PSReadLineOption -Colors @{ InlinePrediction = $PSStyle.Foreground.BrightBlack }

Set-PSReadlineOption -BellStyle None

Set-PSReadlineOption -HistoryNoDuplicates

function eza-ll() {
  eza $(@("--long"); $args)
}

function togif() {
  param (
    [string]$inputPath,
    [string]$outputPath = $null
  )

  if (-not (Test-Path $inputPath)) {
    Write-Host "input file was not found: $inputPath"
    return
  }

  if (-not $outputPath) {
    $outputPath = [System.IO.Path]::ChangeExtension($inputPath, ".gif")
  } elseif ($outputPath -notlike "*.gif") {
    $outputPath = [System.IO.Path]::ChangeExtension($outputPath, ".gif")
  }

  ffmpeg -i $inputPath -filter_complex "[0:v] fps=10,scale=480:-1, split [a][b];[a] palettegen [p];[b][p] paletteuse=dither=none" $outputPath
}

Set-Alias -Name vi -Value nvim
Set-Alias -Name vim -Value nvim
Set-Alias -Name open -Value Invoke-Item

if (Get-Command eza -errorAction SilentlyContinue) {
  Set-Alias -Name ls -Value eza
  Set-Alias -Name ll -Value eza-ll
} else {
  Set-Alias -Name ll -Value Get-ChildItem
}

if (Get-Command bat -errorAction SilentlyContinue) {
  Set-Alias -Name cat -Value bat
}
