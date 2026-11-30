<#
.SYNOPSIS
  Reads weekly Claude and Codex usage from Orca and reports pace and advice.
.DESCRIPTION
  Reads rateLimits from `orca account list --json` without changing settings or accounts.
  Uses the thresholds in the agent operations section of docs/rules/common.md.
  Returns Available=false if Orca or its usage data is unavailable.
  Keep this script ASCII for Windows PowerShell 5.1. The harness installer writes UTF-8 without a BOM.
#>
[CmdletBinding()]
param(
    [ValidateSet('Table', 'Json')]
    [string]$Format = 'Table',
    [int]$PaceMargin = 15,
    [int]$HardLimit = 80
)

$ErrorActionPreference = 'Stop'

function Get-OrcaCommand {
    if ($env:ORCA_CLI_COMMAND) { return $env:ORCA_CLI_COMMAND }
    $command = Get-Command orca -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    $null
}

function New-UsageRow([string]$Pool, $Window) {
    if (-not $Window -or $null -eq $Window.usedPercent) { return $null }
    $elapsed = $null
    if ($Window.resetsAt -and $Window.windowMinutes) {
        $nowMs = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
        $remainingMinutes = ([double]$Window.resetsAt - $nowMs) / 60000
        $elapsed = [Math]::Round(100 * (1 - ($remainingMinutes / [double]$Window.windowMinutes)))
        $elapsed = [Math]::Max(0, [Math]::Min(100, $elapsed))
    }
    $used = [int][Math]::Round([double]$Window.usedPercent)
    $ahead = if ($null -ne $elapsed) { $used - $elapsed } else { $null }
    $state = if ($used -gt $HardLimit) { 'over-limit' }
        elseif ($null -ne $ahead -and $ahead -ge $PaceMargin) { 'ahead-of-pace' }
        else { 'ok' }
    [pscustomobject]@{
        Pool           = $Pool
        UsedPercent    = $used
        WeekElapsed    = $elapsed
        AheadOfPace    = $ahead
        State          = $state
        Resets         = $Window.resetDescription
    }
}

$result = [ordered]@{ Available = $false; Reason = $null; Pools = @(); Advice = @() }
$orca = Get-OrcaCommand
if (-not $orca) {
    $result.Reason = 'Orca CLI not found. Set ORCA_CLI_COMMAND or add orca to PATH.'
} else {
    try {
        $raw = & $orca account list --json 2>$null
        $limits = ($raw | ConvertFrom-Json).result.rateLimits
    } catch {
        $limits = $null
        $result.Reason = "Could not read usage from Orca: $($_.Exception.Message)"
    }
    if ($limits) {
        $rows = @()
        if ($limits.claude -and $limits.claude.status -eq 'ok') {
            $rows += New-UsageRow 'claude' $limits.claude.weekly
            $rows += New-UsageRow 'claude-fable' $limits.claude.fableWeekly
        }
        if ($limits.codex -and $limits.codex.status -eq 'ok') {
            $rows += New-UsageRow 'codex' $limits.codex.weekly
        }
        $rows = @($rows | Where-Object { $_ })
        if ($rows.Count) {
            $result.Available = $true
            $result.Pools = $rows
            $byPool = @{}
            foreach ($row in $rows) { $byPool[$row.Pool] = $row }
            $claudeBusy = $byPool['claude'] -and $byPool['claude'].State -ne 'ok'
            $codexBusy = $byPool['codex'] -and $byPool['codex'].State -ne 'ok'
            $fable = $byPool['claude-fable']
            if ($fable -and $fable.State -eq 'over-limit') {
                $result.Advice += "Claude Fable: above $HardLimit%. Use the next tier for new work and record pending visual review as unverified."
            } elseif ($fable -and $fable.State -eq 'ahead-of-pace') {
                $result.Advice += 'Claude Fable: ahead of pace. Reserve it for craft-builder visual decisions and senior-reviewer final visual checks.'
            }
            if ($claudeBusy -and $codexBusy) {
                $result.Advice += 'Claude and Codex are both above pace or limit. Run fewer workers and prioritize mechanical work.'
            } elseif ($claudeBusy) {
                $result.Advice += 'Claude is above pace or limit. Start new workers with Codex (--agent codex).'
            } elseif ($codexBusy) {
                $result.Advice += 'Codex is above pace or limit. Start new workers with Claude (--agent claude).'
            }
            if (-not $result.Advice.Count) {
                $result.Advice += 'Choose the agent and model for the task type.'
            }
        } elseif (-not $result.Reason) {
            $result.Reason = 'Orca has no Claude or Codex usage data. Check sign-in or usage retrieval.'
        }
    } elseif (-not $result.Reason) {
        $result.Reason = 'The Orca response has no rateLimits field.'
    }
}

if ($Format -eq 'Json') {
    [pscustomobject]$result | ConvertTo-Json -Depth 5
} else {
    if ($result.Available) {
        $result.Pools | Format-Table Pool, UsedPercent, WeekElapsed, AheadOfPace, State, Resets -AutoSize | Out-String | Write-Output
        $result.Advice | ForEach-Object { "- $_" }
    } else {
        "Usage unavailable: $($result.Reason)"
    }
}
