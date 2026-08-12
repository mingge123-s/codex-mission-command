[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Repository,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$AllowedRoot,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$WorktreePath,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-fA-F]{40}$')]
    [string]$ExpectedHead,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string[]]$DurableRef,

    [switch]$Apply
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Write-Outcome {
    param(
        [Parameter(Mandatory = $true)]
        [string]$State,
        [Parameter(Mandatory = $true)]
        [string]$Reason,
        [string]$Path,
        [string]$Head,
        [string]$DurableReference
    )

    $result = [ordered]@{
        state = $State
        reason = $Reason
        worktreePath = $Path
        head = $Head
        durableRef = $DurableReference
        applied = [bool]$Apply
    }
    [Console]::Out.WriteLine(($result | ConvertTo-Json -Compress))
}

function Stop-Retained {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Reason,
        [string]$Path,
        [string]$Head,
        [string]$DurableReference,
        [int]$Code = 20
    )

    Write-Outcome -State 'WORKTREE_RETAINED' -Reason $Reason -Path $Path -Head $Head -DurableReference $DurableReference
    exit $Code
}

function Resolve-DirectoryPath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$LiteralPath,
        [Parameter(Mandatory = $true)]
        [string]$Label
    )

    $item = Get-Item -LiteralPath $LiteralPath -Force -ErrorAction Stop
    if (-not $item.PSIsContainer) {
        throw "$Label is not a directory."
    }
    return [System.IO.Path]::GetFullPath($item.FullName).TrimEnd('\', '/')
}

function Invoke-Git {
    param(
        [Parameter(Mandatory = $true)]
        [string]$WorkingDirectory,
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,
        [switch]$AllowFailure
    )

    $output = @(& git -C $WorkingDirectory @Arguments 2>&1 | ForEach-Object { $_.ToString() })
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0 -and -not $AllowFailure) {
        throw "git failed ($exitCode): $($Arguments -join ' ')"
    }
    return [pscustomobject]@{
        ExitCode = $exitCode
        Output = $output
    }
}

try {
    $repositoryPath = Resolve-DirectoryPath -LiteralPath $Repository -Label 'Repository'
    $allowedRootPath = Resolve-DirectoryPath -LiteralPath $AllowedRoot -Label 'AllowedRoot'
    $worktreeFullPath = Resolve-DirectoryPath -LiteralPath $WorktreePath -Label 'WorktreePath'

    $separator = [System.IO.Path]::DirectorySeparatorChar
    $rootPrefix = $allowedRootPath + $separator
    if (
        $worktreeFullPath.Equals($allowedRootPath, [System.StringComparison]::OrdinalIgnoreCase) -or
        -not $worktreeFullPath.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)
    ) {
        Stop-Retained -Reason 'OUTSIDE_ROOT' -Path $worktreeFullPath
    }
    if ($worktreeFullPath.Equals($repositoryPath, [System.StringComparison]::OrdinalIgnoreCase)) {
        Stop-Retained -Reason 'OUTSIDE_ROOT' -Path $worktreeFullPath
    }

    $rootItem = Get-Item -LiteralPath $allowedRootPath -Force
    $worktreeItem = Get-Item -LiteralPath $worktreeFullPath -Force
    if (
        ($rootItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -or
        ($worktreeItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
    ) {
        Stop-Retained -Reason 'REPARSE_POINT' -Path $worktreeFullPath
    }
    $topLevelReparsePoint = Get-ChildItem -LiteralPath $worktreeFullPath -Force | Where-Object {
        $_.Attributes -band [System.IO.FileAttributes]::ReparsePoint
    } | Select-Object -First 1
    if ($null -ne $topLevelReparsePoint) {
        Stop-Retained -Reason 'REPARSE_POINT' -Path $worktreeFullPath
    }

    $inside = Invoke-Git -WorkingDirectory $repositoryPath -Arguments @('rev-parse', '--is-inside-work-tree')
    if (($inside.Output -join '').Trim() -ne 'true') {
        Stop-Retained -Reason 'OUTSIDE_ROOT' -Path $worktreeFullPath
    }

    $registered = $false
    $worktreeList = Invoke-Git -WorkingDirectory $repositoryPath -Arguments @('worktree', 'list', '--porcelain')
    foreach ($line in $worktreeList.Output) {
        if (-not $line.StartsWith('worktree ')) {
            continue
        }
        $candidateText = $line.Substring(9).Trim()
        if ([string]::IsNullOrWhiteSpace($candidateText)) {
            continue
        }
        $candidate = [System.IO.Path]::GetFullPath($candidateText).TrimEnd('\', '/')
        if ($candidate.Equals($worktreeFullPath, [System.StringComparison]::OrdinalIgnoreCase)) {
            $registered = $true
            break
        }
    }
    if (-not $registered) {
        Stop-Retained -Reason 'OUTSIDE_ROOT' -Path $worktreeFullPath
    }

    $status = Invoke-Git -WorkingDirectory $worktreeFullPath -Arguments @('status', '--porcelain=v1', '--untracked-files=all')
    if ($status.Output.Count -gt 0) {
        Stop-Retained -Reason 'DIRTY' -Path $worktreeFullPath
    }

    $headResult = Invoke-Git -WorkingDirectory $worktreeFullPath -Arguments @('rev-parse', 'HEAD')
    $actualHead = ($headResult.Output | Select-Object -First 1).Trim().ToLowerInvariant()
    if ($actualHead -ne $ExpectedHead.Trim().ToLowerInvariant()) {
        Stop-Retained -Reason 'HEAD_MISMATCH' -Path $worktreeFullPath -Head $actualHead
    }

    $acceptedRef = $null
    foreach ($reference in $DurableRef) {
        $normalizedRef = $reference.Trim()
        if ($normalizedRef -notmatch '^refs/(heads|remotes|tags)/[^\s\x00-\x1F]+$') {
            continue
        }
        $resolved = Invoke-Git -WorkingDirectory $repositoryPath -Arguments @('rev-parse', '--verify', "$normalizedRef^{commit}") -AllowFailure
        if ($resolved.ExitCode -ne 0) {
            continue
        }
        $containsHead = Invoke-Git -WorkingDirectory $repositoryPath -Arguments @('merge-base', '--is-ancestor', $actualHead, $normalizedRef) -AllowFailure
        if ($containsHead.ExitCode -eq 0) {
            $acceptedRef = $normalizedRef
            break
        }
    }
    if ($null -eq $acceptedRef) {
        Stop-Retained -Reason 'HEAD_NOT_DURABLE' -Path $worktreeFullPath -Head $actualHead
    }

    if (-not $Apply) {
        Write-Outcome -State 'WORKTREE_CLEANUP_READY' -Reason 'NONE' -Path $worktreeFullPath -Head $actualHead -DurableReference $acceptedRef
        exit 0
    }

    $removeResult = Invoke-Git -WorkingDirectory $repositoryPath -Arguments @('worktree', 'remove', $worktreeFullPath) -AllowFailure
    if ($removeResult.ExitCode -ne 0) {
        Stop-Retained -Reason 'REMOVE_FAILED' -Path $worktreeFullPath -Head $actualHead -DurableReference $acceptedRef
    }

    $pruneResult = Invoke-Git -WorkingDirectory $repositoryPath -Arguments @('worktree', 'prune', '--expire', 'now') -AllowFailure
    if ($pruneResult.ExitCode -ne 0) {
        Stop-Retained -Reason 'REMOVE_FAILED' -Path $worktreeFullPath -Head $actualHead -DurableReference $acceptedRef
    }

    if (Test-Path -LiteralPath $worktreeFullPath) {
        Stop-Retained -Reason 'REMOVE_FAILED' -Path $worktreeFullPath -Head $actualHead -DurableReference $acceptedRef
    }

    Write-Outcome -State 'WORKTREE_REMOVED' -Reason 'NONE' -Path $worktreeFullPath -Head $actualHead -DurableReference $acceptedRef
    exit 0
}
catch {
    Write-Outcome -State 'WORKTREE_RETAINED' -Reason 'REMOVE_FAILED'
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
