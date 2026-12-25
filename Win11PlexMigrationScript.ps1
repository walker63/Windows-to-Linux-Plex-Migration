# ============================================================
# Plex Windows-to-Linux Migration
# Preferences.xml Automated Generator
# ============================================================

$ErrorActionPreference = "Stop"

# Registry location for the currently logged-in Windows user
$RegistryPath = "Software\Plex, Inc.\Plex Media Server"

# Destination in the current user's Plex directory
$PlexFolder = Join-Path $env:LOCALAPPDATA "Plex Media Server"
$OutputFile = Join-Path $PlexFolder "Preferences.xml"

# The eight values from our previously successful migration
$RequiredValues = @(
    "AnonymousMachineIdentifier"
    "MachineIdentifier"
    "ProcessedMachineIdentifier"
    "PlexOnlineToken"
    "PlexOnlineUsername"
    "PlexOnlineMail"
    "FriendlyName"
    "PublishServerOnPlexOnlineKey"
)

$Registry = $null
$TempFile = $null

Write-Host ""
Write-Host "PLEX MIGRATION - PREFERENCES.XML GENERATOR" -ForegroundColor Cyan
Write-Host "==========================================="

try {

    # Step 1: Locate the current user's Plex registry
    Write-Host "Checking Windows user registry..."

    $Registry = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey(
        $RegistryPath
    )

    if ($null -eq $Registry) {
        throw "Plex registry key not found for current Windows user."
    }

    # Step 2: Verify destination directory
    if (-not (Test-Path -LiteralPath $PlexFolder -PathType Container)) {
        throw "Plex Media Server destination folder not found."
    }

    # Step 3: Protect existing Preferences.xml
    if (Test-Path -LiteralPath $OutputFile) {
        throw "Preferences.xml already exists. No file was overwritten."
    }

    # Step 4: Read and validate the eight approved values
    Write-Host "Reading approved Plex registry values..."

    $Values = @{}

    foreach ($Name in $RequiredValues) {

        if ($Registry.GetValueNames() -notcontains $Name) {
            throw "Required registry value missing: $Name"
        }

        $Kind = $Registry.GetValueKind($Name).ToString()

        $Value = $Registry.GetValue(
            $Name,
            $null,
            [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames
        )

        if ($null -eq $Value) {
            throw "Required registry value is empty: $Name"
        }

        # Handle the publishing preference as a DWORD
        if ($Name -eq "PublishServerOnPlexOnlineKey") {

            if ($Kind -ne "DWord") {
                throw "Unexpected registry data type: $Name"
            }

            $Values[$Name] = ([int]$Value).ToString(
                [Globalization.CultureInfo]::InvariantCulture
            )
        }
        else {

            if ($Kind -notin @("String", "ExpandString")) {
                throw "Unexpected registry data type: $Name"
            }

            $Values[$Name] = [string]$Value

            if ([string]::IsNullOrWhiteSpace($Values[$Name])) {
                throw "Required registry value is empty: $Name"
            }
        }
    }

    Write-Host "All eight registry values verified." -ForegroundColor Green

    # Step 5: Create XML document
    Write-Host "Generating Preferences.xml..."

    $Xml = New-Object System.Xml.XmlDocument

    $Declaration = $Xml.CreateXmlDeclaration(
        "1.0",
        "UTF-8",
        $null
    )

    $Xml.AppendChild($Declaration) | Out-Null

    $Root = $Xml.CreateElement("Preferences")

    foreach ($Name in $RequiredValues) {
        $Root.SetAttribute($Name, $Values[$Name])
    }

    $Xml.AppendChild($Root) | Out-Null

    # Step 6: Save to a temporary file in the destination folder
    $TempFile = Join-Path $PlexFolder (
        [System.IO.Path]::GetRandomFileName()
    )

    $Settings = New-Object System.Xml.XmlWriterSettings
    $Settings.Encoding = New-Object System.Text.UTF8Encoding($false)
    $Settings.Indent = $true

    $Writer = [System.Xml.XmlWriter]::Create(
        $TempFile,
        $Settings
    )

    try {
        $Xml.Save($Writer)
    }
    finally {
        $Writer.Close()
    }

    # Step 7: Reopen and validate generated XML
    Write-Host "Validating generated XML..."

    $Check = New-Object System.Xml.XmlDocument
    $Check.Load($TempFile)

    if ($Check.DocumentElement.Name -ne "Preferences") {
        throw "XML validation failed: incorrect root element."
    }

    foreach ($Name in $RequiredValues) {

        if (-not $Check.DocumentElement.HasAttribute($Name)) {
            throw "XML validation failed: missing attribute $Name"
        }

        if ($Check.DocumentElement.GetAttribute($Name) -cne $Values[$Name]) {
            throw "XML validation failed: attribute mismatch $Name"
        }
    }

    # Step 8: Move into final location without overwriting
    [System.IO.File]::Move($TempFile, $OutputFile)

    $TempFile = $null

    # Step 9: Final confirmation
    Write-Host ""
    Write-Host "==========================================="
    Write-Host "SUCCESS - PREFERENCES.XML CREATED" -ForegroundColor Green
    Write-Host "==========================================="
    Write-Host "Registry values verified: 8"
    Write-Host "XML attributes verified: 8"
    Write-Host "XML validation: PASSED"
    Write-Host "Sensitive values displayed: NONE"
    Write-Host ""
    Write-Host "Output location:"
    Write-Host $OutputFile
    Write-Host ""

}
catch {

    Write-Host ""
    Write-Host "==========================================="
    Write-Host "GENERATION FAILED" -ForegroundColor Red
    Write-Host "==========================================="
    Write-Host $_.Exception.Message -ForegroundColor Yellow
    Write-Host "No existing Preferences.xml was overwritten."
    Write-Host ""

}
finally {

    if ($null -ne $Registry) {
        $Registry.Close()
    }

    if ($null -ne $TempFile) {
        if (Test-Path -LiteralPath $TempFile) {
            Remove-Item -LiteralPath $TempFile -Force
        }
    }

}

Write-Host "Process finished."