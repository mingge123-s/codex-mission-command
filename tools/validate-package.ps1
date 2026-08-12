[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$RepositoryRoot = Split-Path -Parent $PSScriptRoot
$SkillRoot = Join-Path $RepositoryRoot 'mission-command'
$Errors = [System.Collections.Generic.List[string]]::new()

if (-not (Test-Path -LiteralPath (Join-Path $SkillRoot 'SKILL.md') -PathType Leaf)) {
    $Errors.Add('mission-command/SKILL.md is missing.')
}

if (-not (Test-Path -LiteralPath (Join-Path $SkillRoot 'agents/openai.yaml') -PathType Leaf)) {
    $Errors.Add('mission-command/agents/openai.yaml is missing.')
}

$SkillFile = Join-Path $SkillRoot 'SKILL.md'
if (Test-Path -LiteralPath $SkillFile -PathType Leaf) {
    $SkillText = Get-Content -LiteralPath $SkillFile -Raw
    $Frontmatter = [regex]::Match($SkillText, '\A---\r?\n(?<body>.*?)\r?\n---\r?\n', 'Singleline')
    if (-not $Frontmatter.Success) {
        $Errors.Add('SKILL.md must start with YAML frontmatter.')
    }
    else {
        $Keys = [regex]::Matches($Frontmatter.Groups['body'].Value, '(?m)^([A-Za-z0-9_-]+):') |
            ForEach-Object { $_.Groups[1].Value }
        $Unexpected = @($Keys | Where-Object { $_ -notin @('name', 'description') })
        if ($Unexpected.Count -gt 0) {
            $Errors.Add("Unexpected SKILL.md frontmatter key(s): $($Unexpected -join ', ')")
        }
        foreach ($Required in @('name', 'description')) {
            if ($Required -notin $Keys) {
                $Errors.Add("Missing SKILL.md frontmatter key: $Required")
            }
        }
    }
}

Get-ChildItem -LiteralPath $SkillRoot -Recurse -Filter '*.ps1' | ForEach-Object {
    $Tokens = $null
    $ParseErrors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile(
        $_.FullName,
        [ref]$Tokens,
        [ref]$ParseErrors
    )
    foreach ($ParseError in $ParseErrors) {
        $Errors.Add("PowerShell parse error in $($_.FullName): $($ParseError.Message)")
    }
}

Get-ChildItem -LiteralPath $RepositoryRoot -Recurse -Filter '*.md' | ForEach-Object {
    $MarkdownFile = $_
    $Markdown = Get-Content -LiteralPath $MarkdownFile.FullName -Raw
    foreach ($Match in [regex]::Matches($Markdown, '\[[^\]]+\]\(([^)#]+)(?:#[^)]+)?\)')) {
        $Target = $Match.Groups[1].Value
        if ($Target -match '^(https?://|mailto:|#)') {
            continue
        }
        $Resolved = [System.IO.Path]::GetFullPath((Join-Path $MarkdownFile.DirectoryName $Target))
        if (-not (Test-Path -LiteralPath $Resolved)) {
            $Errors.Add("Broken Markdown link in $($MarkdownFile.FullName): $Target")
        }
    }
}

$ForbiddenPatterns = @(
    'C:\\Users\\',
    '/Users/',
    'wxid_',
    'BEGIN [A-Z ]+PRIVATE KEY'
)

Get-ChildItem -LiteralPath $SkillRoot -Recurse -File | ForEach-Object {
    if ($_.Extension -notin @('.md', '.yaml', '.yml', '.ps1', '.json')) {
        return
    }
    $Text = Get-Content -LiteralPath $_.FullName -Raw
    foreach ($Pattern in $ForbiddenPatterns) {
        if ($Text -match $Pattern) {
            $Errors.Add("Forbidden public-package pattern '$Pattern' in $($_.FullName)")
        }
    }
}

if ($Errors.Count -gt 0) {
    $Errors | ForEach-Object { Write-Error $_ }
    exit 1
}

Write-Output 'Package validation passed.'
