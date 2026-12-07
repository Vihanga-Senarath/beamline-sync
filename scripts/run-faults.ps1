Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Nodes = @(
    "http://localhost:8081",
    "http://localhost:8082",
    "http://localhost:8083",
    "http://localhost:8084"
)
$OutDir = "results"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

function Get-LeaderUrl {
    foreach ($u in $Nodes) {
        try {
            $st = Invoke-RestMethod -Uri "$u/status" -TimeoutSec 2
            if ($st.consensus.role -eq "leader") {
                return $u
            }
        } catch {}
    }
    return $Nodes[0]
}

function Send-Fault {
    param(
        [string]$Url,
        [hashtable]$Payload
    )
    $json = $Payload | ConvertTo-Json -Compress
    return Invoke-RestMethod -Uri "$Url/fault" -Method Post -ContentType "application/json" -Body $json -TimeoutSec 3
}

function Send-Write {
    param(
        [string]$Url,
        [hashtable]$Payload
    )
    $json = $Payload | ConvertTo-Json -Compress
    try {
        return Invoke-RestMethod -Uri "$Url/write" -Method Post -ContentType "application/json" -Body $json -TimeoutSec 3
    } catch {
        return $null
    }
}

Write-Host "=== 1. Baseline Writes ===" -ForegroundColor Cyan
Start-Sleep -Seconds 1
$leader = Get-LeaderUrl
Write-Host "Active leader: $leader"
1..4 | ForEach-Object {
    Send-Write -Url $leader -Payload @{
        event_id   = "base-evt-$_"
        client_id  = "c1"
        request_id = "base-req-$_"
        sector     = "cryo-a"
        to_state   = "RAMP"
    } | Out-Null
}

Write-Host "=== 2. Fault 1: Kill Leader ===" -ForegroundColor Cyan
$leader = Get-LeaderUrl
Send-Fault -Url $leader -Payload @{
    type         = "kill_leader"
    scenario_tag = "fault-1-kill-leader"
} | Out-Null
Start-Sleep -Seconds 1
$newLeader = Get-LeaderUrl
Write-Host "New leader after failover: $newLeader"
Invoke-RestMethod -Uri "$newLeader/status" -TimeoutSec 3 | ConvertTo-Json -Depth 6 | Set-Content "$OutDir\after-kill-leader.json"

Write-Host "=== 3. Fault 2: Partition & Heal ===" -ForegroundColor Cyan
Send-Fault -Url $newLeader -Payload @{
    type         = "partition"
    group_a      = @("node-1", "node-2")
    group_b      = @("node-3", "node-4")
    scenario_tag = "fault-2-partition"
} | Out-Null
Start-Sleep -Milliseconds 500
Send-Fault -Url $newLeader -Payload @{
    type         = "heal_partition"
    scenario_tag = "fault-2-heal"
} | Out-Null
Start-Sleep -Milliseconds 500
Invoke-RestMethod -Uri "$newLeader/status" -TimeoutSec 3 | ConvertTo-Json -Depth 6 | Set-Content "$OutDir\after-partition-heal.json"

Write-Host "=== 4. Fault 3: Clock Skew (+6000ms on node-3) ===" -ForegroundColor Cyan
Send-Fault -Url "http://localhost:8083" -Payload @{
    type           = "skew_clock"
    target_node_id = "node-3"
    skew_ms        = 6000
    scenario_tag   = "fault-3-clock-skew"
} | Out-Null
Start-Sleep -Milliseconds 500
Invoke-RestMethod -Uri "http://localhost:8083/status" -TimeoutSec 3 | ConvertTo-Json -Depth 6 | Set-Content "$OutDir\after-clock-skew.json"
Send-Fault -Url "http://localhost:8083" -Payload @{
    type           = "skew_clock"
    target_node_id = "node-3"
    skew_ms        = 0
    scenario_tag   = "reset-skew"
} | Out-Null

Write-Host "=== 5. Fault 4: Restart Node & Catch-Up ===" -ForegroundColor Cyan
Send-Fault -Url "http://localhost:8084" -Payload @{
    type           = "restart_node"
    target_node_id = "node-4"
    scenario_tag   = "fault-4-restart"
} | Out-Null
Start-Sleep -Milliseconds 500
Invoke-RestMethod -Uri "http://localhost:8084/status" -TimeoutSec 3 | ConvertTo-Json -Depth 6 | Set-Content "$OutDir\after-restart.json"

Write-Host "=== 6. Fault 5: Concurrent Conflicting Writes ===" -ForegroundColor Cyan
$leader = Get-LeaderUrl
Send-Write -Url $leader -Payload @{
    event_id   = "conf-1"
    client_id  = "client-a"
    request_id = "req-conf-a"
    sector     = "beamline-1"
    to_state   = "BEAM_READY"
} | Out-Null
Send-Write -Url $leader -Payload @{
    event_id   = "conf-2"
    client_id  = "client-b"
    request_id = "req-conf-b"
    sector     = "beamline-1"
    to_state   = "TRIP"
} | Out-Null
Start-Sleep -Milliseconds 500
Invoke-RestMethod -Uri "$leader/logs?since_seq=0&limit=200" -TimeoutSec 3 | ConvertTo-Json -Depth 6 | Set-Content "$OutDir\final-logs.json"

Write-Host "Done. Snapshots written to .\$OutDir\" -ForegroundColor Green