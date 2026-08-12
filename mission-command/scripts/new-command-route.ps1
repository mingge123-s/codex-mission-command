[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string[]]$UnitCode,

    [string]$ActionCode,

    [string]$ResolvedThreadId,

    [string]$ResolvedHostId
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Stop-RouteHelper {
    param(
        [Parameter(Mandatory = $true)]
        [int]$Code,
        [Parameter(Mandatory = $true)]
        [string]$Message
    )

    [Console]::Error.WriteLine($Message)
    exit $Code
}

function Test-SafeIdentifier {
    param([string]$Value)

    return (
        -not [string]::IsNullOrWhiteSpace($Value) -and
        $Value.Length -le 512 -and
        $Value -notmatch '[\x00-\x1F\x7F]'
    )
}

function New-HexValue {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateRange(1, 128)]
        [int]$ByteCount
    )

    $bytes = New-Object byte[] $ByteCount
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $rng.GetBytes($bytes)
    }
    finally {
        $rng.Dispose()
    }

    return ([System.BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant())
}

try {
    $runtimeThreadId = [Environment]::GetEnvironmentVariable(
        'CODEX_THREAD_ID',
        [EnvironmentVariableTarget]::Process
    )
    $runtimeHostId = [Environment]::GetEnvironmentVariable(
        'CODEX_HOST_ID',
        [EnvironmentVariableTarget]::Process
    )

    if (-not [string]::IsNullOrWhiteSpace($runtimeThreadId)) {
        $threadId = $runtimeThreadId.Trim()
        $addressSource = 'CODEX_THREAD_ID'

        if (
            -not [string]::IsNullOrWhiteSpace($ResolvedThreadId) -and
            $ResolvedThreadId.Trim() -ne $threadId
        ) {
            Stop-RouteHelper 6 'ResolvedThreadId conflicts with CODEX_THREAD_ID.'
        }
    }
    elseif (-not [string]::IsNullOrWhiteSpace($ResolvedThreadId)) {
        $threadId = $ResolvedThreadId.Trim()
        $addressSource = 'NATIVE_THREAD_LOOKUP'
    }
    else {
        Stop-RouteHelper 2 'CODEX_THREAD_ID is unavailable and no native resolved thread ID was supplied.'
    }

    if (-not (Test-SafeIdentifier $threadId)) {
        Stop-RouteHelper 3 'The resolved Codex thread ID is invalid.'
    }

    if (-not [string]::IsNullOrWhiteSpace($runtimeHostId)) {
        $hostId = $runtimeHostId.Trim()

        if (
            -not [string]::IsNullOrWhiteSpace($ResolvedHostId) -and
            $ResolvedHostId.Trim() -ne $hostId
        ) {
            Stop-RouteHelper 6 'ResolvedHostId conflicts with CODEX_HOST_ID.'
        }
    }
    elseif (-not [string]::IsNullOrWhiteSpace($ResolvedHostId)) {
        $hostId = $ResolvedHostId.Trim()
    }
    else {
        $hostId = $null
    }

    if ($null -ne $hostId -and -not (Test-SafeIdentifier $hostId)) {
        Stop-RouteHelper 3 'The resolved Codex host ID is invalid.'
    }

    $normalizedUnits = @()
    foreach ($unit in $UnitCode) {
        $normalized = $unit.Trim().ToUpperInvariant()
        if ($normalized -notmatch '^[A-Z0-9][A-Z0-9_-]{0,31}$') {
            Stop-RouteHelper 3 "Invalid unit code '$unit'."
        }
        if ($normalizedUnits -contains $normalized) {
            Stop-RouteHelper 3 "Duplicate unit code '$normalized'."
        }
        $normalizedUnits += $normalized
    }

    if ([string]::IsNullOrWhiteSpace($ActionCode)) {
        $ActionCode = 'MC-{0}-{1}' -f `
            [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssZ'), `
            (New-HexValue -ByteCount 6).ToUpperInvariant()
    }
    else {
        $ActionCode = $ActionCode.Trim().ToUpperInvariant()
        if ($ActionCode -notmatch '^[A-Z0-9][A-Z0-9._-]{2,63}$') {
            Stop-RouteHelper 3 'ActionCode is invalid.'
        }
    }

    $routes = foreach ($unit in $normalizedUnits) {
        [ordered]@{
            unitCode = $unit
            reportNonce = New-HexValue -ByteCount 32
            firstReportSequence = 1
        }
    }

    $result = [ordered]@{
        protocolVersion = 'mission-command-report/v2'
        actionCode = $ActionCode
        cosThreadId = $threadId
        cosHostId = $hostId
        addressSource = $addressSource
        issuedAtUtc = [DateTime]::UtcNow.ToString('o')
        unitRoutes = @($routes)
    }

    [Console]::Out.WriteLine(($result | ConvertTo-Json -Depth 5 -Compress))
    exit 0
}
catch {
    Stop-RouteHelper 1 'Unexpected command-route helper failure.'
}
