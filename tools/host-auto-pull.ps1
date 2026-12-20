param(
    [int]$IntervalSeconds = 10,
    [string]$Remote = "origin"
)

$ErrorActionPreference = "Continue"

$branch = (git rev-parse --abbrev-ref HEAD).Trim()
if (-not $branch -or $branch -eq "HEAD") {
    Write-Error "Not on a named branch. Check out a branch (e.g. main) before running auto-pull."
    exit 1
}

Write-Host "Watching $Remote/$branch every ${IntervalSeconds}s (Ctrl+C to stop)..." -ForegroundColor Cyan
Write-Host "Only pulls fast-forward commits when your working tree is completely clean." -ForegroundColor DarkGray

while ($true) {
    $dirty = git status --porcelain
    if ($dirty) {
        Write-Host "[$(Get-Date -Format 'HH:mm:ss')] Skipping pull: local uncommitted changes present." -ForegroundColor Yellow
        Start-Sleep -Seconds $IntervalSeconds
        continue
    }

    git fetch $Remote $branch --quiet 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[$(Get-Date -Format 'HH:mm:ss')] Fetch failed (offline or no remote configured yet)." -ForegroundColor DarkYellow
        Start-Sleep -Seconds $IntervalSeconds
        continue
    }

    $local = (git rev-parse HEAD).Trim()
    $remoteHash = (git rev-parse "$Remote/$branch" 2>$null).Trim()
    if ($remoteHash -and $local -ne $remoteHash) {
        Write-Host "[$(Get-Date -Format 'HH:mm:ss')] New commits detected on $Remote/$branch. Pulling..." -ForegroundColor Green
        git pull --ff-only $Remote $branch
        if ($LASTEXITCODE -ne 0) {
            Write-Host "[$(Get-Date -Format 'HH:mm:ss')] Fast-forward pull failed (branches diverged). Resolve manually." -ForegroundColor Red
        }
    }

    Start-Sleep -Seconds $IntervalSeconds
}
