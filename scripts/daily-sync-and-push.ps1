# Daily automation: 1) start local server in the background if not running (left running), try /api/sync
# 2) push whatever local data exists to the deployed Render site.
# Registered in Windows Task Scheduler (task name: IG_Dashboard_DailySync).

$ErrorActionPreference = 'Continue'
$projectDir = "C:\Users\donga\OneDrive\Desktop\클로드코드\ig-recruit-dashboard"
$remoteUrl = "https://ig-recruit-dashboard.onrender.com"
$logFile = Join-Path $projectDir "scripts\daily-sync-log.txt"

function Log($msg) {
    $line = "[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg
    Add-Content -Path $logFile -Value $line
}

Set-Location $projectDir
Log "=== daily sync started ==="

$portInUse = $null
try {
    $portInUse = Get-NetTCPConnection -LocalPort 3000 -State Listen -ErrorAction SilentlyContinue
} catch {}

if (-not $portInUse) {
    # Start it in the background (no window) and LEAVE IT RUNNING, so http://localhost:3000 works all day.
    Log "local server not running, starting it in the background (kept running)"
    # (Start-Process -Wait would also wait for the server itself, which never exits - so wait for the launcher only.)
    $launcher = Start-Process -FilePath "wscript.exe" -ArgumentList "`"$projectDir\start-dashboard-hidden.vbs`" /silent" -PassThru
    $launcher.WaitForExit(30000) | Out-Null
    Start-Sleep -Seconds 2
} else {
    Log "local server already running"
}

try {
    Invoke-RestMethod -Method Post -Uri "http://localhost:3000/api/sync" -TimeoutSec 90 | Out-Null
    Log "sync succeeded"
} catch {
    Log "sync failed (continuing anyway): $($_.Exception.Message)"
}

try {
    $pushOutput = node scripts\push-to-remote.js $remoteUrl 2>&1 | Out-String
    Log "push-remote output: $pushOutput"
} catch {
    Log "push-remote failed: $($_.Exception.Message)"
}

Log "=== daily sync finished ==="
