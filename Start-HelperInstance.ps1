function Invoke-HelperTask {
    <#
    .SYNOPSIS
        Spawns a helper OpenCode instance to execute a task
    
    .PARAMETER Task
        The task description to send to the helper
    
    .PARAMETER WorkingDir
        Working directory for the helper (defaults to current)
    
    .PARAMETER TimeoutSeconds
        Max time to wait (default 120)
    
    .EXAMPLE
        Invoke-HelperTask -Task "Parse the last 100 lines of log.txt and find errors"
    #>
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
    
    $taskFile = Join-Path $tempDir "task.txt"
    $outputFile = Join-Path $tempDir "output.txt"
    
    Set-Content -Path $taskFile -Value $Task -Encoding UTF8
    
    $opencodeExe = "C:\Users\soperbp\AppData\Local\opencode\opencode-cli.exe"
    if (-not (Test-Path $opencodeExe)) {
        throw "OpenCode not found at $opencodeExe"
    }
    
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "cmd.exe"
    $psi.Arguments = "/c echo.|`"$opencodeExe`" --dir `"$WorkingDir`" run `type `"$taskFile`"`" > `"$outputFile`" 2>&1"
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.WorkingDirectory = $WorkingDir
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    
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
    
    $result = [PSCustomObject]@{
        TaskId = $taskId
        ExitCode = $exitCode
        ElapsedSeconds = [math]::Round($elapsed.TotalSeconds, 2)
        TimedOut = $timedOut
        WorkingDir = $WorkingDir
        OutputFile = $outputFile
    }
    
    if (Test-Path $outputFile) {
        $result | Add-Member -NotePropertyName "Output" -NotePropertyValue (Get-Content $outputFile -Raw) -Force
    }
    
    if (-not $KeepTempFiles) {
        Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    
    return $result
}

Set-Alias -Name helper -Value Invoke-HelperTask