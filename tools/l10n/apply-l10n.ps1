<#
.SYNOPSIS
    Applies the zh-CN localization to a working copy of the upstream OpenDriverUpdater source.

.DESCRIPTION
    Non-invasive design: upstream source files are NOT modified in git. This script
    transforms a build workspace (for example the GitHub Actions checkout) just
    before compiling:

      1. Applies tools/l10n/patches/zh-CN.patch to the App project sources
         (adds x:Uid attributes, replaces hardcoded strings with Loc lookups).
      2. Copies tools/l10n/overlay/Loc.cs into the App project.
      3. Regenerates Strings/<lang>/Resources.resw from tools/l10n/<lang>.json.
      4. Runs verify.ps1 against the transformed tree.

    Because the fork only adds files under tools/l10n and .github/workflows,
    syncing from upstream stays conflict-free. If upstream changes code covered by
    zh-CN.patch, this script stops with an error and the patch must be refreshed.

.PARAMETER WorkDir
    Repository root / workspace to transform. Defaults to the repo containing this script.

.PARAMETER Revert
    Undo the changes made by this script in WorkDir (reverse patch + remove generated files).

.PARAMETER SkipVerify
    Skip the verification step after applying (not recommended).
#>
[CmdletBinding()]
param(
    [string]$WorkDir = '',
    [switch]$Revert,
    [switch]$SkipVerify
)

$ErrorActionPreference = 'Stop'

$l10nDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($WorkDir)) {
    $WorkDir = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
$WorkDir = (Resolve-Path -LiteralPath $WorkDir).Path.TrimEnd('\', '/')
$appDir = Join-Path $WorkDir 'src\OpenDriverUpdater.App'
$stringsDir = Join-Path $appDir 'Strings'
$localizationDir = Join-Path $appDir 'Localization'
$patch = Join-Path $l10nDir 'patches\zh-CN.patch'
$overlayDir = Join-Path $l10nDir 'overlay'

if (-not (Test-Path -LiteralPath $patch)) {
    throw "Patch file not found: $patch"
}

function Invoke-GitApply {
    param([string[]]$Arguments)

    Push-Location -LiteralPath $WorkDir
    try {
        & git apply --ignore-whitespace --whitespace=nowarn @Arguments
        return $LASTEXITCODE
    }
    finally {
        Pop-Location
    }
}

if ($Revert) {
    $code = Invoke-GitApply @('--reverse', '--check', $patch)
    if ($code -eq 0) {
        $code = Invoke-GitApply @('--reverse', $patch)
        if ($code -ne 0) { throw 'Failed to reverse-apply the localization patch.' }
        Write-Host 'Reverted localization patch.'
    }
    else {
        Write-Host 'Localization patch is not applied (nothing to reverse).'
    }
    if (Test-Path -LiteralPath $stringsDir) { Remove-Item -LiteralPath $stringsDir -Recurse -Force }
    if (Test-Path -LiteralPath $localizationDir) { Remove-Item -LiteralPath $localizationDir -Recurse -Force }
    Write-Host 'Removed generated Strings/ and Localization/ folders.'
    return
}

# 1. Apply the source patch (idempotent: skip if it is already applied).
$checkCode = Invoke-GitApply @('--check', $patch)
if ($checkCode -eq 0) {
    $applyCode = Invoke-GitApply @($patch)
    if ($applyCode -ne 0) { throw 'Failed to apply the localization patch.' }
    Write-Host 'Applied tools/l10n/patches/zh-CN.patch.'
}
else {
    $reverseCode = Invoke-GitApply @('--reverse', '--check', $patch)
    if ($reverseCode -eq 0) {
        Write-Host 'Localization patch is already applied; skipping.'
    }
    else {
        throw @'
The localization patch does not apply to this source tree.
Upstream likely changed one of the files covered by tools/l10n/patches/zh-CN.patch.
Rebase/refresh the patch against the new upstream source, then run this script again.
'@
    }
}

# 2. Copy overlay files (new files only, e.g. Localization/Loc.cs).
if (-not (Test-Path -LiteralPath $localizationDir)) {
    New-Item -ItemType Directory -Path $localizationDir -Force | Out-Null
}
Get-ChildItem -LiteralPath $overlayDir -File | ForEach-Object {
    $destination = Join-Path $localizationDir $_.Name
    Copy-Item -LiteralPath $_.FullName -Destination $destination -Force
    Write-Host "Copied overlay $($_.Name) -> $destination"
}

# 3. Generate .resw resource files from tools/l10n/<lang>.json.
& (Join-Path $l10nDir 'sync-resw.ps1') -OutDir $stringsDir

# 4. Verify the transformed tree.
if (-not $SkipVerify) {
    & (Join-Path $l10nDir 'verify.ps1') -WorkDir $WorkDir
    if ($LASTEXITCODE -ne 0) { throw 'Localization verification failed.' }
}

Write-Host 'zh-CN localization applied successfully.'
