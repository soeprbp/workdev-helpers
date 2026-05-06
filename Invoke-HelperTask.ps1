# Invoke-HelperTask.ps1
# Spawns a helper OpenCode instance to execute a task
# Usage: .\Invoke-HelperTask.ps1 -Task "Your task description" -WorkingDir "C:\path"

param(
    [Parameter(Mandatory=$true)]
    [string]$Task,
    
    [string]$WorkingDir = "",
    
    [int]$TimeoutSeconds = 120,
    
    [switch]$KeepTempFiles
)

$startTime = Get-Date

if ([string]::IsNullOrWhiteSpace($WorkingDir)) {
    $WorkingDir = $PWD.Path
}

$taskId = [guid]::NewGuid().ToString().Substring(0,8)
$tempDir = Join-Path $env:TEMP "opencode-helper-$taskId"
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null | Out-Null

$outputFile = Join-Path $tempDir "output.txt"

$opencodeExe = "C:\Users\soperbp\AppData\Local\opencode\opencode-cli.exe"
if (-not (Test-Path $opencodeExe)) {
    Write-Error "OpenCode not found at $opencodeExe"
    exit 1
}

Write-Host "Executing task with OpenCode helper..." -ForegroundColor Cyan
Write-Host "Task: $Task" -ForegroundColor Gray
Write-Host "WorkingDir: $WorkingDir" -ForegroundColor Gray

$escapedTask = $Task -replace '"', '`"'

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = "cmd.exe"
$psi.Arguments = "/c `"$opencodeExe`" run `"$escapedTask`" --pure --dir `"$WorkingDir`" > `"$outputFile`" 2>&1"
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true
$psi.WorkingDirectory = $WorkingDir

$process = [System.Diagnostics.Process]::Start($psi)
$completed = $process.WaitForExit($TimeoutSeconds * 1000)

if (-not $completed) {
    $process.Kill()
    $exitCode = -1
    $timedOut = $true
} else {
    $exitCode = $process.ExitCode
    $timedOut = $false
}

$elapsed = (Get-Date) - $startTime

Write-Host ""
Write-Host "=== Results ===" -ForegroundColor Green
Write-Host "ExitCode: $exitCode" -ForegroundColor $(if ($exitCode -eq 0) { "Green" } else { "Yellow" })
Write-Host "Elapsed: $($elapsed.TotalSeconds.ToString('F1'))s" -ForegroundColor Gray
Write-Host "TimedOut: $timedOut" -ForegroundColor Gray

if (Test-Path $outputFile) {
    Write-Host ""
    Write-Host "=== Output ===" -ForegroundColor Cyan
    Get-Content $outputFile
}

if (-not $KeepTempFiles) {
    Write-Host ""
    Write-Host "Cleaning up temp files..." -ForegroundColor Gray
    Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
}

exit $exitCode