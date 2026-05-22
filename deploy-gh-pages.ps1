# Run this script from your Windows account after GitHub CLI auth is complete.
# It will create the GitHub repo, push the site, and enable Pages.

param(
    [string]$RepoName = 'crochette14',
    [string]$Owner = ''
)

$sitePath = Join-Path $env:USERPROFILE 'site'
Set-Location $sitePath

$gh = Join-Path $env:USERPROFILE 'bin\gh.exe'
if (-not (Test-Path $gh)) {
    Write-Error "GitHub CLI not found at $gh"
    exit 1
}

# Ensure the local branch is main
git branch -M main

# Determine GitHub owner if not provided
if (-not $Owner) {
    $Owner = & $gh api user --jq .login
    if ($LASTEXITCODE -ne 0 -or -not $Owner) {
        Write-Error 'Unable to determine GitHub username. Please provide -Owner or verify gh auth.'
        exit 1
    }
}

# Set remote origin if missing
& git remote get-url origin > $null 2>&1
if ($LASTEXITCODE -ne 0) {
    git remote add origin "https://github.com/$Owner/$RepoName.git"
}

# Create remote repo if it doesn't exist and push the current site
& $gh repo view "$Owner/$RepoName" --json name > $null 2>&1
if ($LASTEXITCODE -ne 0) {
    # Try to create the repo. Capture output in case gh returns non-zero when remote add fails.
    $createOutput = & $gh repo create "$Owner/$RepoName" --public --source . --push 2>&1
    if ($LASTEXITCODE -ne 0) {
        # If creation reported an error, verify whether the repo actually exists now.
        & $gh repo view "$Owner/$RepoName" --json name > $null 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Error 'Failed to create GitHub repo.'
            exit 1
        } else {
            Write-Warning "gh repo create returned non-zero but repo exists. Continuing. Output: $createOutput"
        }
    }

    # Ensure remote 'origin' points to the new repo URL (use HTTPS URL)
    $repoUrl = & $gh repo view "$Owner/$RepoName" --json url --jq .url
    if (-not $repoUrl) {
        Write-Error 'Could not determine repository URL.'
        exit 1
    }
    & git remote get-url origin > $null 2>&1
    if ($LASTEXITCODE -eq 0) { git remote remove origin }
    git remote add origin $repoUrl
    git push -u origin main
} else {
    git push -u origin main
}

# Enable GitHub Pages from the main branch root
$pagesResult = & $gh api repos/$Owner/$RepoName/pages --method POST -f source='{"branch":"main","path":"/"}'
if ($LASTEXITCODE -ne 0) {
    Write-Warning "Could not enable Pages automatically. The repo may already exist or Pages may already be enabled."
} else {
    Write-Output "GitHub Pages enabled.\n$pagesResult"
}

# Show repo and pages URL
$repoUrl = & $gh repo view $RepoName --json url --jq .url
Write-Output "Repository created/pushed: $repoUrl"
Write-Output "Expected Pages URL: https://$Owner.github.io/$RepoName/"
