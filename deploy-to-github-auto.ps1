param(
    [Parameter(Mandatory = $true)]
    [string]$RepositoryName,

    [ValidateSet("public", "private", "internal")]
    [string]$Visibility = "public",

    [string]$CommitMessage = "chore: deploy to GitHub (auto)"
)

$ErrorActionPreference = 'Stop'

function Write-Info($msg) { Write-Host "[INFO] $msg" -ForegroundColor Cyan }
function Write-Warn($msg) { Write-Host "[WARN] $msg" -ForegroundColor Yellow }
function Write-Err($msg) { Write-Host "[ERROR] $msg" -ForegroundColor Red }

function Exec($cmd, $ignoreError=$false) {
    Write-Info "$cmd"
    $prev = $LASTEXITCODE
    $LASTEXITCODE = 0
    cmd.exe /c $cmd
    if (-not $ignoreError -and $LASTEXITCODE -ne 0) {
        throw "Command failed ($LASTEXITCODE): $cmd"
    }
    return $LASTEXITCODE
}

# 1) Ensure git and gh are installed
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Err "git is not installed or not on PATH. Please install Git and retry."
    exit 1
}
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    Write-Err "GitHub CLI (gh) is not installed or not on PATH. Install from https://cli.github.com/ and retry."
    exit 1
}

# 2) Ensure gh auth
Write-Info "Checking GitHub auth status..."
$authOk = $false
try {
    gh auth status *> $null
    if ($LASTEXITCODE -eq 0) { $authOk = $true }
} catch { $authOk = $false }

if (-not $authOk) {
    Write-Warn "You are not logged into GitHub CLI. A browser window may open for login."
    Exec "gh auth login -w"
    gh auth status *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Err "GitHub authentication is required. Please run 'gh auth login' and retry."
        exit 1
    }
}

# 3) Determine owner (your GitHub username)
Write-Info "Retrieving GitHub username..."
$Owner = (& gh api user -q ".login").Trim()
if (-not $Owner) {
    Write-Err "Failed to determine GitHub username."
    exit 1
}
Write-Info "GitHub owner: $Owner"

# 4) Ensure local git repo
$gitDir = Join-Path (Get-Location) ".git"
if (-not (Test-Path $gitDir)) {
    Write-Info "Initializing new git repository..."
    Exec "git init"
}

# Ensure main as default branch
$branch = (git rev-parse --abbrev-ref HEAD 2>$null).Trim()
if (-not $branch) {
    Write-Info "Creating 'main' branch..."
    Exec "git checkout -b main"
} elseif ($branch -ne "main") {
    Write-Info "Renaming branch '$branch' to 'main'..."
    Exec "git branch -M main"
}

# 5) Ensure GitHub repo exists
$FullRepo = "$Owner/$RepositoryName"
$repoExists = $true
try {
    gh repo view $FullRepo --json name -q .name *> $null
    if ($LASTEXITCODE -ne 0) { $repoExists = $false }
} catch { $repoExists = $false }

if (-not $repoExists) {
    Write-Info "Creating GitHub repository '$FullRepo' ($Visibility)..."
    # --source . and --remote origin auto-sets remote; avoid immediate push to control flow
    Exec "gh repo create $FullRepo --$Visibility --source . --remote origin --disable-wiki --disable-issues --confirm"
}

# 6) Ensure remote origin
$originUrl = ""
try { $originUrl = (git remote get-url origin 2>$null).Trim() } catch { $originUrl = "" }
if (-not $originUrl) {
    $originUrl = "https://github.com/$FullRepo.git"
    Write-Info "Setting remote origin to $originUrl"
    Exec "git remote add origin $originUrl" $false
}

# 7) Commit changes if any
$changes = (git status --porcelain).Trim()
if ($changes) {
    Write-Info "Staging and committing changes..."
    Exec "git add -A"
    $timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss zzz")
    $msg = "$CommitMessage - $timestamp"
    Exec "git commit -m \"$msg\"" $false
} else {
    Write-Info "No local changes to commit."
}

# 8) Push to main
Write-Info "Pushing to origin/main..."
Exec "git push -u origin main" $false

# 9) Show repository URL
$repoUrl = "https://github.com/$FullRepo"
Write-Host "\nSuccess! Repository URL: $repoUrl" -ForegroundColor Green
