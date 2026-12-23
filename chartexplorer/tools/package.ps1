<#
.SYNOPSIS
Builds the sample and packs it as a release's ZIP: out\release\ChartExplorer-<version>.zip
#>
param([string]$Lumi = (Join-Path $PSScriptRoot '..\..\..\lumi\bin\lumi.exe'))
$ErrorActionPreference = 'Stop'
$Project = Split-Path $PSScriptRoot
$File = Join-Path $Project 'ChartExplorer.lumiproj'
$Version = (Get-Content $File -Raw | ConvertFrom-Json).versionInfo.version

& $Lumi build $File | Out-Host
if ($LASTEXITCODE) { throw 'the build failed' }

$Name = "ChartExplorer-$Version"
$Release = Join-Path $Project 'out\release'
$Stage = Join-Path $Release $Name
if (Test-Path $Stage) { Remove-Item $Stage -Recurse }
New-Item -ItemType Directory $Stage -Force | Out-Null
Copy-Item (Join-Path $Project 'bin\ChartExplorer.exe'), (Join-Path $Project 'docs\licenses.txt') $Stage
Copy-Item (Join-Path $Project 'bin\data') $Stage -Recurse

$Zip = "$Stage.zip"
if (Test-Path $Zip) { Remove-Item $Zip }
[IO.Compression.ZipFile]::CreateFromDirectory($Stage, $Zip, 'Optimal', $true)
Remove-Item $Stage -Recurse
Get-FileHash $Zip | Format-List Path, Hash
