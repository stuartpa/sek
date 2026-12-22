# Builds the SpecExplorerKit release assets into ./dist:
#   - spec-kit-sek.zip   : the Spec Kit extension (extension.yml at archive root)
#   - SpecExplorerKit.Tool.<version>.nupkg : the `sek` .NET global tool
#   - SpecExplorerKit.Modeling.<version>.nupkg : the downstream model-program runtime
# and prints the extension zip's SHA-256 (for the community catalog entry).

param(
    [string]$Version,
    [string]$Configuration = 'Release'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$extDir = Join-Path $root 'extensions/spec-kit-sek'
$buildVersion = ([xml](Get-Content -Raw (Join-Path $root 'Directory.Build.props'))).Project.PropertyGroup.VersionPrefix
if (!$Version) { $Version = $buildVersion }
$manifest = Get-Content -Raw (Join-Path $extDir 'extension.yml')
if ($Version -ne $buildVersion -or $manifest -notmatch ('(?m)^  version: "' + [regex]::Escape($Version) + '"\s*$')) {
    throw "SEK package version $Version must match Directory.Build.props and extension.yml."
}
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null

# 1) Extension archive: zip the *contents* of extensions/spec-kit-sek so that
#    extension.yml sits at the root of the archive (required by `specify extension add`).
$extZip = Join-Path $dist 'spec-kit-sek.zip'
if (Test-Path $extZip) { Remove-Item $extZip -Force }
Compress-Archive -Path (Join-Path $extDir '*') -DestinationPath $extZip
$sha = (Get-FileHash -Algorithm SHA256 $extZip).Hash.ToLower()
Write-Host "Extension archive : $extZip"
Write-Host "SHA-256           : $sha"

# 2) The `sek` .NET global tool package.
# Ensure the Linux x64 Z3 native is cached so the packed tool bundles it (Microsoft.Z3
# ships win-x64 + osx-x64 natives but no linux-x64); the tool then works on Linux too.
& (Join-Path $PSScriptRoot 'fetch-z3-linux.ps1')
$cli = Join-Path $root 'src/Sek.Cli/Sek.Cli.csproj'
dotnet pack $cli -c $Configuration -o $dist /p:Version=$Version
if ($LASTEXITCODE) { throw 'SEK tool packaging failed.' }
$modeling = Join-Path $root 'src/Sek.Modeling/Sek.Modeling.csproj'
dotnet pack $modeling -c $Configuration -o $dist /p:Version=$Version
if ($LASTEXITCODE) { throw 'SEK modeling package failed.' }

# A local rebuild is not the published zip, even when the version matches.
$catalog = Join-Path $root 'extensions/catalog.community.json'
if (Test-Path $catalog) {
    $json = Get-Content -Raw $catalog | ConvertFrom-Json
    $json.extensions[0].version = $Version
    $json.extensions[0].download_url = "https://github.com/stuartpa/sek/releases/download/v$Version/spec-kit-sek.zip"
    $json.extensions[0].sha256 = $sha
    ($json | ConvertTo-Json -Depth 10) | Set-Content -Path (Join-Path $dist 'catalog.community.json') -Encoding UTF8
}
