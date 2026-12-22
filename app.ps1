param([Parameter(Mandatory=$true, Position=0)][string] $InputPath)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
function Read-Text($Value, [string]$Name) {
    if ($Value -isnot [string] -or [string]::IsNullOrWhiteSpace($Value)) {
        throw "$Name must be a nonempty string"
    }
    return $Value.Trim()
}

function Read-Records($Value, [string]$Name) {
    if ($Value -isnot [array]) { throw "$Name must be a JSON array" }
    foreach ($entry in $Value) {
        if ($entry -isnot [System.Collections.IDictionary]) {
            throw "$Name must contain JSON objects"
        }
    }
    return ,$Value
}

function Read-Boolean($Value, [string]$Name) {
    if ($Value -isnot [bool]) { throw "$Name must be true or false" }
    return $Value
}

function Read-Whole($Value, [string]$Name, [int]$Minimum, [int]$Maximum) {
    if (($Value -isnot [long] -and $Value -isnot [int] -and $Value -isnot [double]) -or
        -not [double]::IsFinite($Value) -or [Math]::Truncate($Value) -ne $Value -or
        $Value -lt $Minimum -or $Value -gt $Maximum) {
        throw "$Name must be a whole number between $Minimum and $Maximum"
    }
    return [int]$Value
}

function Read-Date($Value, [string]$Name) {
    $date = [datetime]::MinValue
    if ($Value -isnot [string] -or -not [datetime]::TryParseExact(
        $Value, 'yyyy-MM-dd', [cultureinfo]::InvariantCulture,
        [Globalization.DateTimeStyles]::None, [ref]$date)) {
        throw "$Name must be a valid date in yyyy-MM-dd format"
    }
    return $date
}

function Invoke-Analysis($data) {
    $asOf = Read-Date $data['as_of'] 'as_of'
    $soon = Read-Whole $data['due_soon_days'] 'due_soon_days' 0 365
    $assets = Read-Records $data['assets'] 'assets'
    $ids = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $counts = [ordered]@{ current = 0; due_soon = 0; overdue = 0; missing = 0; follow_up = 0 }
    $report = @(foreach ($asset in $assets) {
        $id = Read-Text $asset['id'] 'asset id'
        $label = Read-Text $asset['label'] "label for $id"
        if (-not $ids.Add($id)) { throw "Duplicate asset id $id" }

        $inspection = $asset['inspection']
        $days = $null
        $due = $null
        $status = 'missing'
        if ($null -ne $inspection) {
            if ($inspection -isnot [System.Collections.IDictionary]) {
                throw "inspection for $id must be a JSON object or null"
            }
            $checked = Read-Date $inspection['checked_on'] "checked_on for $id"
            $next = Read-Date $inspection['next_due'] "next_due for $id"
            $followUp = Read-Boolean $inspection['follow_up_open'] "follow_up_open for $id"
            if ($checked -gt $asOf -or $next -lt $checked) {
                throw "Dates for $id must place the check on or before as_of and next_due on or after the check"
            }
            $due = $inspection['next_due']
            $days = ($next - $asOf).Days
            $status = if ($followUp) { 'follow_up' }
                      elseif ($days -lt 0) { 'overdue' }
                      elseif ($days -le $soon) { 'due_soon' }
                      else { 'current' }
        }
        $counts[$status]++
        [ordered]@{ id = $id; label = $label; status = $status; next_due = $due; days_to_due = $days }
    })
    return [ordered]@{ as_of = $data['as_of']; due_today = @($report | Where-Object { $_.days_to_due -eq 0 } | ForEach-Object { $_.id }); record_counts = $counts; assets = $report }
}

try {
    $payload = Get-Content -LiteralPath $InputPath -Raw | ConvertFrom-Json -AsHashtable -NoEnumerate
    if ($payload -isnot [System.Collections.IDictionary]) { throw 'Input must be a JSON object' }
    Invoke-Analysis $payload | ConvertTo-Json -Depth 30 -Compress
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 2
}
