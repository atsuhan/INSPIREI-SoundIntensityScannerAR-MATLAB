<#
.SYNOPSIS
  Orca が持つプラン使用量（Claude／Codex の週間枠）を読み、週の経過率との差と推奨を返す。
.DESCRIPTION
  `orca account list --json` の rateLimits を読むだけで、設定やアカウントは変更しない。
  判定の閾値は docs/rules/common.md の「上位モデルの消費ペース」「Orcaでの並列運用とエージェント切替」に合わせる。
  Orca が無い／使用量を取得できない環境では Available=false を返す（その場合は規則どおり省略してよい）。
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
    $result.Reason = 'Orca CLI が見つからない（ORCA_CLI_COMMAND 未設定、PATH に orca なし）'
} else {
    try {
        $raw = & $orca account list --json 2>$null
        $limits = ($raw | ConvertFrom-Json).result.rateLimits
    } catch {
        $limits = $null
        $result.Reason = "Orca から使用量を取得できない: $($_.Exception.Message)"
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
                $result.Advice += 'Claude Fable: 80%超。新規の上位モデル起動は控え、2番手で進める。残った視覚の最終確認は未検証として記録する。'
            } elseif ($fable -and $fable.State -eq 'ahead-of-pace') {
                $result.Advice += 'Claude Fable: ペース超過。craft-builder の視覚判断の核心と senior-reviewer の最終確認だけに絞る。'
            }
            if ($claudeBusy -and $codexBusy) {
                $result.Advice += 'Claude・Codex とも余裕なし。並列数を減らし、機械的な作業を優先する。'
            } elseif ($claudeBusy) {
                $result.Advice += 'Claude が余裕なし。新しい worker は Codex（--agent codex）で起動する。'
            } elseif ($codexBusy) {
                $result.Advice += 'Codex が余裕なし。新しい worker は Claude（--agent claude）で起動する。'
            }
            if (-not $result.Advice.Count) {
                $result.Advice += '余裕あり。作業種別どおりにエージェントとモデルを選ぶ。'
            }
        } elseif (-not $result.Reason) {
            $result.Reason = 'Orca に Claude／Codex の使用量が無い（未サインイン、または取得失敗）'
        }
    } elseif (-not $result.Reason) {
        $result.Reason = 'Orca の応答に rateLimits が無い'
    }
}

if ($Format -eq 'Json') {
    [pscustomobject]$result | ConvertTo-Json -Depth 5
} else {
    if ($result.Available) {
        $result.Pools | Format-Table Pool, UsedPercent, WeekElapsed, AheadOfPace, State, Resets -AutoSize | Out-String | Write-Output
        $result.Advice | ForEach-Object { "- $_" }
    } else {
        "使用量を確認できない: $($result.Reason)"
    }
}
