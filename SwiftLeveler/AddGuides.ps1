# Swift Leveler: wraps your guide files into ImportedGuides.lua so the game can read them.
# Reads .txt, .md and .lua files from the "Swift Leveler Guides" folder next to your Interface
# folder, and the guide packs of any Guidelime_* addons you have installed. Nothing is uploaded.
$addon = $PSScriptRoot
$game = (Resolve-Path (Join-Path $addon "..\..\..")).Path
$folder = Join-Path $game "Swift Leveler Guides"
if (-not (Test-Path $folder)) { New-Item -ItemType Directory -Path $folder | Out-Null }

$files = @()
$files += Get-ChildItem -Path $folder -File -Recurse | Where-Object { $_.Extension -in ".txt", ".md", ".lua" }
$packs = Get-ChildItem -Path (Join-Path $addon "..") -Directory -Filter "Guidelime_*" -ErrorAction SilentlyContinue
foreach ($p in $packs) { $files += Get-ChildItem -Path $p.FullName -File -Recurse -Filter "*.lua" }

function LongString([string]$s) {
  $eq = "="
  while ($s.Contains("]" + $eq + "]")) { $eq += "=" }
  return "[" + $eq + "[" + "`n" + $s + "]" + $eq + "]"
}

$out = New-Object System.Text.StringBuilder
[void]$out.AppendLine("-- Made by Add my guides.bat. Run it again after adding or changing guide files.")
[void]$out.AppendLine("SwiftLevelerGuideFiles = {}")
$n = 0
foreach ($f in $files) {
  $text = [IO.File]::ReadAllText($f.FullName)
  if ($f.Extension -eq ".lua" -and $text -notmatch "[Rr]egisterGuide") { continue }
  $name = $f.Name
  if ($f.FullName.StartsWith($folder) -eq $false) { $name = $f.Directory.Name + "/" + $f.Name }
  [void]$out.AppendLine("SwiftLevelerGuideFiles[#SwiftLevelerGuideFiles + 1] = { file = " + (LongString $name) + ", text = " + (LongString $text) + " }")
  $n++
}
[IO.File]::WriteAllText((Join-Path $addon "ImportedGuides.lua"), $out.ToString(), (New-Object System.Text.UTF8Encoding $false))
Write-Host "Swift Leveler: added $n guide file(s). Type /reload in the game."
Write-Host "Put more guides in: $folder"
