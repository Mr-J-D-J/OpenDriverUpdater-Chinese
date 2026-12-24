<#
.SYNOPSIS
    Verifies a source tree to which apply-l10n.ps1 has been applied.

.DESCRIPTION
    Checks performed:
      1. tools/l10n/en-US.json and tools/l10n/zh-CN.json have the same keys and no empty values.
      2. Strings/<lang>/Resources.resw in the working tree match the JSON files.
      3. Every x:Uid="..." used in XAML has at least one matching "<uid>.<Property>" resource key.
      4. Every Loc.Get("...") / Loc.Format("...") key used in C# exists in the translation files.
      5. Reports resource keys that are not referenced anywhere (warning only).

    Exits with a non-zero code on any error so it can be used as a CI gate.
#>
[CmdletBinding()]
param(
    [string]$WorkDir = ''
)

$ErrorActionPreference = 'Stop'

$l10nDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($WorkDir)) {
    $WorkDir = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
$WorkDir = (Resolve-Path -LiteralPath $WorkDir).Path
$appDir = Join-Path $WorkDir 'src\OpenDriverUpdater.App'
$stringsDir = Join-Path $appDir 'Strings'

if (-not (Test-Path -LiteralPath (Join-Path $appDir 'Localization\Loc.cs'))) {
    Write-Host 'ERROR: Localization has not been applied to this tree. Run tools/l10n/apply-l10n.ps1 first.'
    exit 1
}

# 1 + 2: key parity and generated .resw files are present and up to date.
try {
    & (Join-Path $l10nDir 'sync-resw.ps1') -OutDir $stringsDir -Check
}
catch {
    Write-Host "ERROR: $($_.Exception.Message)"
    exit 1
}

$en = [IO.File]::ReadAllText((Join-Path $l10nDir 'en-US.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$knownKeys = @{}
foreach ($property in $en.PSObject.Properties) { $knownKeys[$property.Name] = $true }

$problems = New-Object System.Collections.Generic.List[string]
$referenced = @{}

# 3: every x:Uid in XAML has resources.
$xamlFiles = Get-ChildItem -LiteralPath $appDir -Recurse -File -Filter '*.xaml'
$uidRegex = [regex]'x:Uid\s*=\s*"([^"]+)"'
$uidCount = 0
foreach ($file in $xamlFiles) {
    $text = [IO.File]::ReadAllText($file.FullName, [Text.Encoding]::UTF8)
    foreach ($match in $uidRegex.Matches($text)) {
        $uidCount++
        $uid = $match.Groups[1].Value
        $prefix = "$uid."
        $found = $false
        foreach ($key in $knownKeys.Keys) {
            if ($key.StartsWith($prefix, [StringComparison]::Ordinal)) {
                $found = $true
                $referenced[$key] = $true
            }
        }
        if (-not $found) {
            $relative = $file.FullName.Substring($WorkDir.Length).TrimStart('\', '/')
            $problems.Add("${relative}: x:Uid `"$uid`" has no resource key starting with `"$prefix`"")
        }
    }
}
if ($uidCount -eq 0) {
    $problems.Add('No x:Uid found in XAML. The localization patch does not appear to be applied.')
}

# 4: every Loc.Get / Loc.Format key in C# exists.
$csFiles = Get-ChildItem -LiteralPath (Join-Path $WorkDir 'src') -Recurse -File -Filter '*.cs'
$locRegex = [regex]'Loc\.(?:Get|Format)\(\s*"([^"]+)"'
foreach ($file in $csFiles) {
    $text = [IO.File]::ReadAllText($file.FullName, [Text.Encoding]::UTF8)
    foreach ($match in $locRegex.Matches($text)) {
        $key = $match.Groups[1].Value
        if (-not $knownKeys.ContainsKey($key)) {
            $relative = $file.FullName.Substring($WorkDir.Length).TrimStart('\', '/')
            $problems.Add("${relative}: missing translation key `"$key`"")
        }
        else {
            $referenced[$key] = $true
        }
    }
}

if ($problems.Count -gt 0) {
    Write-Host 'Localization verification failed:'
    foreach ($problem in $problems) { Write-Host "  - $problem" }
    exit 1
}

# 5: unused keys are only a warning. Keys like DeviceClass_* and Common_Status* are
#    used through computed names and therefore listed here even though they are used.
$unused = New-Object System.Collections.Generic.List[string]
foreach ($key in $knownKeys.Keys) {
    if (-not $referenced.ContainsKey($key)) { $unused.Add($key) }
}
if ($unused.Count -gt 0) {
    Write-Host "WARNING: $($unused.Count) translation key(s) are not directly referenced (may be used via computed names):"
    foreach ($key in ($unused | Sort-Object)) { Write-Host "  - $key" }
}

Write-Host "Localization OK: $($knownKeys.Count) keys, $uidCount x:Uid entries, $($xamlFiles.Count) XAML files, $($csFiles.Count) C# files."
