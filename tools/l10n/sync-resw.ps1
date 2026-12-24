<#
.SYNOPSIS
    Generates the WinUI 3 .resw files from tools/l10n/<lang>.json into an output folder.

.DESCRIPTION
    tools/l10n/en-US.json and tools/l10n/zh-CN.json are the single source of truth
    for every localized UI string. This script turns them into:

        <OutDir>/en-US/Resources.resw
        <OutDir>/zh-CN/Resources.resw

    apply-l10n.ps1 calls this automatically for the app project inside the build
    workspace. Pass -Check to verify existing .resw files without writing them.
#>
[CmdletBinding()]
param(
    [string]$OutDir = '',
    [switch]$Check
)

$ErrorActionPreference = 'Stop'

$languages = @('en-US', 'zh-CN')
$l10nDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($OutDir)) {
    $OutDir = Join-Path $l10nDir 'generated'
}

function Read-TranslationFile {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Missing translation file: $Path"
    }

    $json = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8) | ConvertFrom-Json
    $map = [ordered]@{}
    foreach ($property in $json.PSObject.Properties) {
        $map[$property.Name] = [string]$property.Value
    }
    return $map
}

function New-ReswContent {
    param([System.Collections.Specialized.OrderedDictionary]$Map)

    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('<?xml version="1.0" encoding="utf-8"?>')
    [void]$sb.AppendLine('<root>')
    [void]$sb.AppendLine('  <xsd:schema id="root" xmlns="" xmlns:xsd="http://www.w3.org/2001/XMLSchema" xmlns:msdata="urn:schemas-microsoft-com:xml-msdata">')
    [void]$sb.AppendLine('    <xsd:import namespace="http://www.w3.org/XML/1998/namespace" />')
    [void]$sb.AppendLine('    <xsd:element name="root" msdata:IsDataSet="true">')
    [void]$sb.AppendLine('      <xsd:complexType>')
    [void]$sb.AppendLine('        <xsd:choice maxOccurs="unbounded">')
    [void]$sb.AppendLine('          <xsd:element name="metadata">')
    [void]$sb.AppendLine('            <xsd:complexType>')
    [void]$sb.AppendLine('              <xsd:sequence>')
    [void]$sb.AppendLine('                <xsd:element name="value" type="xsd:string" minOccurs="0" />')
    [void]$sb.AppendLine('              </xsd:sequence>')
    [void]$sb.AppendLine('              <xsd:attribute name="name" use="required" type="xsd:string" />')
    [void]$sb.AppendLine('              <xsd:attribute name="type" type="xsd:string" />')
    [void]$sb.AppendLine('              <xsd:attribute name="mimetype" type="xsd:string" />')
    [void]$sb.AppendLine('              <xsd:attribute ref="xml:space" />')
    [void]$sb.AppendLine('            </xsd:complexType>')
    [void]$sb.AppendLine('          </xsd:element>')
    [void]$sb.AppendLine('          <xsd:element name="assembly">')
    [void]$sb.AppendLine('            <xsd:complexType>')
    [void]$sb.AppendLine('              <xsd:attribute name="alias" type="xsd:string" />')
    [void]$sb.AppendLine('              <xsd:attribute name="name" type="xsd:string" />')
    [void]$sb.AppendLine('            </xsd:complexType>')
    [void]$sb.AppendLine('          </xsd:element>')
    [void]$sb.AppendLine('          <xsd:element name="data">')
    [void]$sb.AppendLine('            <xsd:complexType>')
    [void]$sb.AppendLine('              <xsd:sequence>')
    [void]$sb.AppendLine('                <xsd:element name="value" type="xsd:string" minOccurs="0" msdata:Ordinal="1" />')
    [void]$sb.AppendLine('                <xsd:element name="comment" type="xsd:string" minOccurs="0" msdata:Ordinal="2" />')
    [void]$sb.AppendLine('              </xsd:sequence>')
    [void]$sb.AppendLine('              <xsd:attribute name="name" type="xsd:string" use="required" msdata:Ordinal="1" />')
    [void]$sb.AppendLine('              <xsd:attribute name="type" type="xsd:string" msdata:Ordinal="3" />')
    [void]$sb.AppendLine('              <xsd:attribute name="mimetype" type="xsd:string" msdata:Ordinal="4" />')
    [void]$sb.AppendLine('              <xsd:attribute ref="xml:space" />')
    [void]$sb.AppendLine('            </xsd:complexType>')
    [void]$sb.AppendLine('          </xsd:element>')
    [void]$sb.AppendLine('          <xsd:element name="resheader">')
    [void]$sb.AppendLine('            <xsd:complexType>')
    [void]$sb.AppendLine('              <xsd:sequence>')
    [void]$sb.AppendLine('                <xsd:element name="value" type="xsd:string" minOccurs="0" msdata:Ordinal="1" />')
    [void]$sb.AppendLine('              </xsd:sequence>')
    [void]$sb.AppendLine('              <xsd:attribute name="name" type="xsd:string" use="required" />')
    [void]$sb.AppendLine('            </xsd:complexType>')
    [void]$sb.AppendLine('          </xsd:element>')
    [void]$sb.AppendLine('        </xsd:choice>')
    [void]$sb.AppendLine('      </xsd:complexType>')
    [void]$sb.AppendLine('    </xsd:element>')
    [void]$sb.AppendLine('  </xsd:schema>')
    [void]$sb.AppendLine('  <resheader name="resmimetype">')
    [void]$sb.AppendLine('    <value>text/microsoft-resx</value>')
    [void]$sb.AppendLine('  </resheader>')
    [void]$sb.AppendLine('  <resheader name="version">')
    [void]$sb.AppendLine('    <value>2.0</value>')
    [void]$sb.AppendLine('  </resheader>')
    [void]$sb.AppendLine('  <resheader name="reader">')
    [void]$sb.AppendLine('    <value>System.Resources.ResXResourceReader, System.Windows.Forms, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b77a5c561934e089</value>')
    [void]$sb.AppendLine('  </resheader>')
    [void]$sb.AppendLine('  <resheader name="writer">')
    [void]$sb.AppendLine('    <value>System.Resources.ResXResourceWriter, System.Windows.Forms, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b77a5c561934e089</value>')
    [void]$sb.AppendLine('  </resheader>')

    foreach ($key in $Map.Keys) {
        $escapedKey = [System.Security.SecurityElement]::Escape([string]$key)
        $escapedValue = [System.Security.SecurityElement]::Escape([string]$Map[$key])
        [void]$sb.AppendLine("  <data name=`"$escapedKey`" xml:space=`"preserve`">")
        [void]$sb.AppendLine("    <value>$escapedValue</value>")
        [void]$sb.AppendLine('  </data>')
    }

    [void]$sb.AppendLine('</root>')
    return $sb.ToString()
}

# --- Load translations -------------------------------------------------------

$maps = @{}
foreach ($lang in $languages) {
    $maps[$lang] = Read-TranslationFile (Join-Path $l10nDir "$lang.json")
}

$allKeys = New-Object System.Collections.Generic.List[string]
foreach ($lang in $languages) {
    foreach ($key in $maps[$lang].Keys) {
        if (-not $allKeys.Contains($key)) { $allKeys.Add($key) }
    }
}

$problems = New-Object System.Collections.Generic.List[string]
foreach ($key in $allKeys) {
    foreach ($lang in $languages) {
        if (-not $maps[$lang].Contains($key)) {
            $problems.Add("  missing in $lang.json: $key")
        }
        elseif ([string]::IsNullOrWhiteSpace([string]$maps[$lang][$key])) {
            $problems.Add("  empty value in $lang.json: $key")
        }
    }
}
if ($problems.Count -gt 0) {
    throw ("Translation files are out of sync:`n" + ($problems -join "`n"))
}

# --- Write or verify .resw files ---------------------------------------------

$utf8Bom = New-Object System.Text.UTF8Encoding($true)

foreach ($lang in $languages) {
    $content = New-ReswContent $maps[$lang]
    $outPath = Join-Path $OutDir "$lang\Resources.resw"

    if ($Check) {
        if (-not (Test-Path -LiteralPath $outPath)) {
            throw "Missing $outPath. Run tools/l10n/sync-resw.ps1 -OutDir ... or apply-l10n.ps1 first."
        }
        $existing = [IO.File]::ReadAllText($outPath, [Text.Encoding]::UTF8)
        if (($existing -replace "`r`n", "`n") -ne ($content -replace "`r`n", "`n")) {
            throw "$outPath is out of date. Re-run apply-l10n.ps1 (or tools/l10n/sync-resw.ps1)."
        }
    }
    else {
        $dir = Split-Path -Parent $outPath
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
        [IO.File]::WriteAllText($outPath, $content, $utf8Bom)
        Write-Host "Wrote $outPath ($($maps[$lang].Count) strings)"
    }
}
