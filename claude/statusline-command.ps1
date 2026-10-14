#!/usr/bin/env pwsh

# Read JSON from stdin
$inputJson = [Console]::In.ReadToEnd()

# for debugging
#$inputJson | Set-Content -Path D:/tmp/claude_input.json

$data = $inputJson | ConvertFrom-Json

# Helper: safely get nested property by dot-notation key
function Get-JsonValue {
    param($obj, [string]$key)
    $val = $obj
    foreach ($p in $key -split '\.') {
        if ($null -eq $val) { return '' }
        $val = $val.$p
    }
    return "$val"
}

function Format-RemainingTime($ts) {
    if ($ts.TotalSeconds -le 0) {
        return "expired"
    }

    $days = [math]::Floor($ts.TotalDays)
    $hours = $ts.Hours
    $minutes = $ts.Minutes

    if ($days -gt 0) {
        return "($days" + "d $hours" + "h left)"
    }
    elseif ($hours -gt 0) {
        return "($hours" + "h $minutes" + "m left)"
    }
    else {
        return "($minutes" + "m left)"
    }
}

# ANSI Color Codes
$ESC     = [char]27
$CYAN    = "$ESC[36m"
$GREEN   = "$ESC[32m"
$YELLOW  = "$ESC[33m"
$RED     = "$ESC[31m"
$BLUE    = "$ESC[34m"
$RESET   = "$ESC[0m"

# Parse fields
$cwd                     = Get-JsonValue $data "cwd"
$currentModel           = Get-JsonValue $data "model.id"
$contextUsedPercent      = [int](Get-JsonValue $data "context_window.used_percentage")
$contextRemainingPercent = [int](Get-JsonValue $data "context_window.remaining_percentage")

# Current git branch
$currentBranch = "UNKNOWN"
$branch = git -C "$cwd" branch --show-current 2>$null
if ($LASTEXITCODE -eq 0) {
    $currentBranch = if ($branch) { $branch } else { "(detached)" }
}

# Progress bar builder
function New-Bar([int]$percent) {
    $filled = [Math]::Floor($percent / 10)
    $empty  = 10 - $filled
    return ('#' * $filled) + ('-' * $empty)
}

# Rate limit line (rate_limits may be missing before the first response or with API keys)
function Format-LimitLine([string]$label, $limit) {
    if ($null -eq $limit -or $null -eq $limit.used_percentage) {
        return "- ${label}: $(New-Bar 0) n/a"
    }

    $percent = [int]$limit.used_percentage
    $color = ""
    if ($percent -ge 70) { $color = $YELLOW }
    if ($percent -ge 90) { $color = $RED    }

    $formatPercent = "{0,3}" -f $percent
    $line = "-${color} ${label}: $(New-Bar $percent) ${formatPercent}%"

    $stamp = [long]0
    if ([long]::TryParse("$($limit.resets_at)", [ref]$stamp) -and $stamp -gt 0) {
        $resetTime = [System.DateTimeOffset]::FromUnixTimeSeconds($stamp)
        $remainingString = Format-RemainingTime ($resetTime - [System.DateTimeOffset]::UtcNow)
        $resets = $resetTime.ToLocalTime().ToString("yyyy-MM-dd HH:mm:ss zzz")
        $line += ", reset: ${resets} ${RESET} ${remainingString}"
    }
    else {
        $line += " ${RESET}"
    }
    return $line
}

# Select colors
$contextColor = ""
if ($contextUsedPercent -ge 80) { $contextColor = $YELLOW }
if ($contextUsedPercent -ge 90) { $contextColor = $RED    }

# Output (matches bash version layout)
Write-Output "- ${cwd} | branch: ${currentBranch} | model: ${currentModel} |${contextColor} context_window_used: ${contextUsedPercent}% ${RESET}"
Write-Output (Format-LimitLine "current" $data.rate_limits.five_hour)
Write-Output (Format-LimitLine "   week" $data.rate_limits.seven_day)
