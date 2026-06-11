#Requires -RunAsAdministrator

<#
.SYNOPSIS
    Automates PowerShell 7 environment setup with oh-my-posh, Terminal-Icons, PSFzf, zoxide, DockerCompletion.
.DESCRIPTION
    Installs/configures: PowerShell 7, oh-my-posh, JetBrainsMono Nerd Font, fzf, zoxide,
    PSReadLine predictive intellisense, Terminal-Icons, PSFzf, DockerCompletion,
    WinGet.CommandNotFound, VS Code terminal settings.
    All modules stored locally (not on OneDrive).
.NOTES
    Run as Administrator. Re-login or restart VS Code after completion.
#>

$ErrorActionPreference = 'Stop'
$Host.UI.RawUI.WindowTitle = 'Setup-PowerShellEnv'

# ── Helper functions ──────────────────────────────────────────────────────────

function Write-Step($msg) { Write-Host ">> $msg" -ForegroundColor Cyan }
function Write-OK    { Write-Host "   OK" -ForegroundColor Green }
function Write-Skip  { Write-Host "   SKIP (already installed)" -ForegroundColor Yellow }

function Test-Command($cmd) { Get-Command $cmd -ErrorAction SilentlyContinue }

# ── Minimal TOML parser ───────────────────────────────────────────────────────

function ConvertFrom-Toml($path) {
    $config = @{ _sections = @{} }
    $section = '__root__'
    Get-Content $path | ForEach-Object {
        $line = $_ -replace '#.*', '' -replace '\s+$', ''
        if ($line -match '^\[(.+)\]$') { $section = $Matches[1]; return }
        if ($line -match '^"?(.+?)"?\s*=\s*"(.+)"$') { $config["$section.$($Matches[1])"] = $Matches[2] }
        elseif ($line -match '^"?(.+?)"?\s*=\s*(true|false)$') { $config["$section.$($Matches[1])"] = $Matches[2] -eq 'true' }
        elseif ($line -match '^"?(.+?)"?\s*=\s*\[(.+)\]$') { $config["$section.$($Matches[1])"] = $Matches[2] -split ', ' | ForEach-Object { $_.Trim('" ') } }
        elseif ($line -match '^"?(.+?)"?\s*=\s*(.+)$') { $config["$section.$($Matches[1])"] = $Matches[2] }
    }
    $config
}

# ── Load config.toml ──────────────────────────────────────────────────────────

$scriptDir = Split-Path -Parent $PSCommandPath
$configPath = Join-Path $scriptDir 'config.toml'
if (-not (Test-Path $configPath)) { throw "config.toml not found at $configPath" }
$cfg = ConvertFrom-Toml $configPath

$HOME = $env:USERPROFILE
$params = @{
    LocalModulesPath  = "$HOME\$($cfg.'paths.localModulesDir')"
    LocalScriptsPath  = "$HOME\$($cfg.'paths.localScriptsDir')"
    ProfileDir        = "$HOME\$($cfg.'paths.profileDir')"
    ProfilePath       = "$HOME\$($cfg.'paths.profileDir')\Microsoft.PowerShell_profile.ps1"
    ThemeDir          = "$HOME\$($cfg.'paths.themeDir')"
    ThemeFile         = "$HOME\$($cfg.'paths.themeDir')\$($cfg.'theme.name').omp.json"
    VSCodeSettings    = "$env:APPDATA\Code\User\settings.json"
}

# ── 1. Install PowerShell 7 ───────────────────────────────────────────────────

Write-Step "PowerShell 7"
if ($cfg.'tools.installPowerShell7') {
    if (-not (Test-Command pwsh)) {
        winget install --id Microsoft.PowerShell --source winget --accept-package-agreements --accept-source-agreements
        Write-OK
    } else { Write-Skip }
} else { Write-Host "   SKIP (disabled in config)" -ForegroundColor Yellow }

# ── 2. Install oh-my-posh ─────────────────────────────────────────────────────

Write-Step "oh-my-posh"
if ($cfg.'tools.installOhMyPosh') {
    if (-not (Test-Command oh-my-posh)) {
        winget install --id JanDeDobbeleer.OhMyPosh --source winget --accept-package-agreements --accept-source-agreements
        Write-OK
    } else { Write-Skip }
} else { Write-Host "   SKIP (disabled in config)" -ForegroundColor Yellow }

# ── 3. Install JetBrainsMono Nerd Font ────────────────────────────────────────

Write-Step "JetBrainsMono Nerd Font"
if ($cfg.'tools.installNerdFont') {
    if (-not (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts' -Name 'JetBrainsMono NF Regular (TrueType)' -ErrorAction SilentlyContinue)) {
        winget install --id DEVCOM.JetBrainsMonoNerdFont --source winget --accept-package-agreements --accept-source-agreements
        Write-OK
    } else { Write-Skip }
} else { Write-Host "   SKIP (disabled in config)" -ForegroundColor Yellow }

# ── 4. Install fzf ────────────────────────────────────────────────────────────

Write-Step "fzf"
if ($cfg.'tools.installFzf') {
    if (-not (Test-Command fzf)) {
        winget install --id junegunn.fzf --source winget --accept-package-agreements --accept-source-agreements
        Write-OK
    } else { Write-Skip }
} else { Write-Host "   SKIP (disabled in config)" -ForegroundColor Yellow }

# ── 5. Install zoxide ─────────────────────────────────────────────────────────

Write-Step "zoxide"
if ($cfg.'tools.installZoxide') {
    if (-not (Test-Command zoxide)) {
        winget install --id ajeetdsouza.zoxide --source winget --accept-package-agreements --accept-source-agreements
        Write-OK
    } else { Write-Skip }
} else { Write-Host "   SKIP (disabled in config)" -ForegroundColor Yellow }

# ── 6. Create local module/script directories ─────────────────────────────────

Write-Step "Local module & script directories"
New-Item -ItemType Directory -Path $params.LocalModulesPath -Force | Out-Null
New-Item -ItemType Directory -Path $params.LocalScriptsPath -Force | Out-Null
New-Item -ItemType Directory -Path $params.ProfileDir -Force | Out-Null
New-Item -ItemType Directory -Path $params.ThemeDir -Force | Out-Null

$env:PSModulePath = "$($params.LocalModulesPath);$env:PSModulePath"
$env:Path = "$($params.LocalScriptsPath);$env:Path"
Write-OK

# ── 7. Install & save PowerShell modules ──────────────────────────────────────

Write-Step "PowerShell modules (Terminal-Icons, DockerCompletion)"

$modules = $cfg.'modules.names'
foreach ($mod in $modules) {
    $savedPath = Join-Path $params.LocalModulesPath $mod
    if (-not (Test-Path $savedPath)) {
        Install-Module $mod -Force -Scope CurrentUser -ErrorAction SilentlyContinue
        Save-Module $mod -Path $params.LocalModulesPath -ErrorAction SilentlyContinue
    }
}
Write-OK

# ── 7b. Custom format file (folder items count, file sizes in KB/MB/GB) ──

Write-Step "Custom format file for Terminal-Icons"
$customFormat = @'
<?xml version="1.0" encoding="utf-8"?>
<Configuration>
    <ViewDefinitions>
        <View>
            <Name>children</Name>
            <ViewSelectedBy>
                <SelectionSetName>FileSystemTypes</SelectionSetName>
            </ViewSelectedBy>
            <TableControl>
                <TableHeaders>
                    <TableColumnHeader><Label>Mode</Label><Width>7</Width><Alignment>left</Alignment></TableColumnHeader>
                    <TableColumnHeader><Label>LastWriteTime</Label><Width>25</Width><Alignment>right</Alignment></TableColumnHeader>
                    <TableColumnHeader><Label>Length</Label><Width>14</Width><Alignment>right</Alignment></TableColumnHeader>
                    <TableColumnHeader><Label>Name</Label></TableColumnHeader>
                </TableHeaders>
                <TableRowEntries>
                    <TableRowEntry>
                        <Wrap/>
                        <TableColumnItems>
                            <TableColumnItem><PropertyName>Mode</PropertyName></TableColumnItem>
                            <TableColumnItem>
                                <ScriptBlock>[String]::Format('{0,10}  {1,8}', $_.LastWriteTime.ToString('d'), $_.LastWriteTime.ToString('t'))</ScriptBlock>
                            </TableColumnItem>
                            <TableColumnItem>
                                <ScriptBlock>if ($_.GetType().Name -eq 'DirectoryInfo') { "$($_.GetFileSystemInfos().Count) items" } else { $l = $_.Length; if ($l -ge 1GB) { '{0:N2} GB' -f ($l / 1GB) } elseif ($l -ge 1MB) { '{0:N2} MB' -f ($l / 1MB) } elseif ($l -ge 1KB) { '{0:N2} KB' -f ($l / 1KB) } else { "$l B" } }</ScriptBlock>
                            </TableColumnItem>
                            <TableColumnItem>
                                <ScriptBlock>Terminal-Icons\Format-TerminalIcons $_</ScriptBlock>
                            </TableColumnItem>
                        </TableColumnItems>
                    </TableRowEntry>
                </TableRowEntries>
            </TableControl>
        </View>
    </ViewDefinitions>
</Configuration>
'@
$customFormatFile = Join-Path $params.ProfileDir 'custom.format.ps1xml'
Set-Content -Path $customFormatFile -Value $customFormat -Encoding UTF8
Write-OK

# ── 8. oh-my-posh theme (catppuccin_mocha) ────────────────────────────────────

Write-Step "oh-my-posh catppuccin theme"
$themeJson = @'
{
  "$schema": "https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/schema.json",
  "palette": {
    "os": "#ACB0BE",
    "closer": "p:os",
    "pink": "#F5C2E7",
    "lavender": "#B4BEFE",
    "blue": "#89B4FA"
  },
  "blocks": [
    {
      "type": "prompt",
      "alignment": "left",
      "segments": [
        { "type": "os", "style": "diamond", "foreground": "p:os", "background": "#1E1E2E", "leading_diamond": "\ueb72", "template": " {{ if .WSL }}WSL at {{ end }}{{.Icon}} " },
        { "type": "path", "style": "powerline", "powerline_symbol": "\ue0bc", "foreground": "p:lavender", "background": "#1E1E2E", "template": " \ue5ff {{ .Path }} " },
        { "type": "git", "style": "powerline", "powerline_symbol": "\ue0bc", "foreground": "p:pink", "background": "#1E1E2E", "template": " {{ .UpstreamIcon }}{{ .HEAD }}{{ .BranchStatus }} " },
        { "type": "executiontime", "style": "powerline", "powerline_symbol": "\ue0bc", "foreground": "p:closer", "background": "#1E1E2E", "template": " {{ .FormattedMs }} ", "enabled": true }
      ],
      "newline": true
    },
    {
      "type": "prompt",
      "alignment": "left",
      "segments": [
        { "type": "text", "style": "plain", "foreground": "p:blue", "template": "\u276f " }
      ]
    }
  ],
  "final_space": true,
  "version": 2
}
'@
Set-Content -Path $params.ThemeFile -Value $themeJson -Encoding UTF8
Write-OK

# ── 9. PowerShell profile ─────────────────────────────────────────────────────

Write-Step "PowerShell profile"
                     $profileContent = @'
# PowerShell Profile
$env:PSModulePath = "$HOME\__MODULES_DIR__;$env:PSModulePath"
$env:Path = "$HOME\__SCRIPTS_DIR__;$env:Path"

$formatFile = "$HOME\__PROFILE_DIR__\custom.format.ps1xml"
if (Test-Path $formatFile) { Update-FormatData -PrependPath $formatFile }

try {
    Set-PSReadLineOption -PredictionSource __PREDICTION_SOURCE__
    Set-PSReadLineOption -PredictionViewStyle __PREDICTION_VIEW_STYLE__
} catch {}
Set-PSReadLineOption -ShowToolTips

Set-PSReadLineKeyHandler -Key UpArrow -Function __KEY_UP__
Set-PSReadLineKeyHandler -Key DownArrow -Function __KEY_DOWN__
Set-PSReadLineKeyHandler -Key "Ctrl+Spacebar" -Function __KEY_CTRL_SPACE__
Set-PSReadLineKeyHandler -Key "Ctrl+RightArrow" -Function __KEY_CTRL_RIGHT__
Set-PSReadLineKeyHandler -Key Tab -Function __KEY_TAB__

$global:__FirstPrompt = $true
$script:OmpConfig = "$env:USERPROFILE\__THEME_DIR__\__THEME_NAME__.omp.json"

function prompt {
    if ($global:__FirstPrompt) {
        Write-Host "Initialisation..." -NoNewline
        $ok = $true
        try {
            Import-Module Terminal-Icons -ErrorAction SilentlyContinue
            Import-Module PSFzf -ErrorAction SilentlyContinue
            Set-PsFzfOption -PSReadlineKeyHandler Ctrl+t -EnableFd -ErrorAction SilentlyContinue
            Import-Module Microsoft.WinGet.CommandNotFound -ErrorAction SilentlyContinue
            Import-Module DockerCompletion -ErrorAction SilentlyContinue
            if (Get-Command zoxide -ErrorAction SilentlyContinue) {
                Invoke-Expression ((zoxide init powershell) -join "`n")
            }
            Invoke-Expression ((oh-my-posh init pwsh --config $script:OmpConfig) -join "`n")
        } catch {
            Write-Host "`nERREUR: $_" -ForegroundColor Red
            $ok = $false
        }
        if ($ok) {
            $global:__FirstPrompt = $false
            Write-Host " OK" -ForegroundColor Green
        } else {
            Write-Host " ERREUR" -ForegroundColor Red
        }
    }
    if (-not $global:__FirstPrompt) {
        try {
            return & (Get-Module oh-my-posh-core) { prompt }
        } catch {}
    }
    return "PS $($executionContext.SessionState.Path.CurrentLocation)$('>' * ($nestedPromptLevel + 1)) "
}
'@
                     $profileContent = $profileContent `
                         -replace '__MODULES_DIR__', $cfg.'paths.localModulesDir'.Replace('/', '\') `
                         -replace '__SCRIPTS_DIR__', $cfg.'paths.localScriptsDir'.Replace('/', '\') `
                         -replace '__PROFILE_DIR__', $cfg.'paths.profileDir'.Replace('/', '\') `
                         -replace '__THEME_DIR__', $cfg.'paths.themeDir'.Replace('/', '\') `
                         -replace '__THEME_NAME__', $cfg.'theme.name' `
                         -replace '__PREDICTION_SOURCE__', $cfg.'psreadline.predictionSource' `
                         -replace '__PREDICTION_VIEW_STYLE__', $cfg.'psreadline.predictionViewStyle' `
                         -replace '__KEY_UP__', $cfg.'keys.upArrow' `
                         -replace '__KEY_DOWN__', $cfg.'keys.downArrow' `
                         -replace '__KEY_CTRL_SPACE__', $cfg.'keys.ctrlSpacebar' `
                         -replace '__KEY_CTRL_RIGHT__', $cfg.'keys.ctrlRightArrow' `
                         -replace '__KEY_TAB__', $cfg.'keys.tab'

Set-Content -Path $params.ProfilePath -Value $profileContent -Encoding UTF8
Write-OK

# ── 10. Register profile in the correct $PROFILE path ─────────────────────────

Write-Step "Profile registration (stub in Documents folder)"
$docPath = [Environment]::GetFolderPath('MyDocuments')
$stubDir = Join-Path $docPath 'PowerShell'
New-Item -ItemType Directory -Path $stubDir -Force | Out-Null
$stubPath = Join-Path $stubDir 'Microsoft.PowerShell_profile.ps1'
$profileDirForStub = $cfg.'paths.profileDir'.Replace('/','\')
if (-not (Select-String -Path $stubPath -Pattern [regex]::Escape($profileDirForStub) -Quiet -ErrorAction SilentlyContinue)) {
    Set-Content -Path $stubPath -Value @"
# Stub: redirige vers le profil local (hors OneDrive)
. "$HOME\$profileDirForStub\Microsoft.PowerShell_profile.ps1"
"@ -Encoding UTF8
}
Write-OK

# ── 11. Registry: fix User Shell Folders (OneDrive redirection) ──────────────

Write-Step "Registry: Documents folder path"
if ($cfg.'onedrive.fixRegistry') {
    $shellFolders = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    $currentDocs = (Get-ItemProperty -Path $shellFolders -Name 'Personal' -ErrorAction SilentlyContinue).Personal
    if ($currentDocs -match 'OneDrive') {
        $localDocs = Join-Path $HOME 'Documents'
        if (-not (Test-Path $localDocs)) { New-Item -ItemType Directory -Path $localDocs -Force | Out-Null }
        Set-ItemProperty -Path $shellFolders -Name 'Personal' -Value $localDocs
        Write-OK
    } else {
        Write-Skip
    }
} else { Write-Host "   SKIP (disabled in config)" -ForegroundColor Yellow }

# ── 12. VS Code settings ─────────────────────────────────────────────────────

Write-Step "VS Code terminal settings"
$vscodeDir = Split-Path $params.VSCodeSettings -Parent
New-Item -ItemType Directory -Path $vscodeDir -Force | Out-Null

$vscodeConfig = @{}
if (Test-Path $params.VSCodeSettings) {
    $vscodeConfig = Get-Content $params.VSCodeSettings -Raw | ConvertFrom-Json -AsHashtable
}

$vscodeConfig['terminal.integrated.fontFamily'] = $cfg.'vscode.fontFamily'
$vscodeConfig['terminal.integrated.defaultProfile.windows'] = $cfg.'vscode.defaultProfile'

if (-not $vscodeConfig.ContainsKey('terminal.integrated.profiles.windows')) {
    $vscodeConfig['terminal.integrated.profiles.windows'] = @{
        'PowerShell' = @{
            source = 'PowerShell'
            path   = $cfg.'vscode.pwshPath'
            icon   = 'terminal-powershell'
        }
    }
} elseif (-not $vscodeConfig['terminal.integrated.profiles.windows'].ContainsKey('PowerShell')) {
    $vscodeConfig['terminal.integrated.profiles.windows']['PowerShell'] = @{
        source = 'PowerShell'
        path   = $cfg.'vscode.pwshPath'
        icon   = 'terminal-powershell'
    }
}

$vscodeConfig | ConvertTo-Json -Depth 10 | Set-Content -Path $params.VSCodeSettings -Encoding UTF8
Write-OK

# ── 13. Update PowerShell help ───────────────────────────────────────────────

Write-Step "Update PowerShell help"
Update-Help -Module Microsoft.PowerShell.*, PSReadLine -ErrorAction SilentlyContinue
Write-OK

# ── Done ──────────────────────────────────────────────────────────────────────

Write-Host "`n=== Setup complete ===" -ForegroundColor Green
Write-Host "1. Close and reopen VS Code (or reload window)" -ForegroundColor Yellow
Write-Host "2. Open a new terminal — wait for 'Initialisation... OK' (first prompt may take 30-60s)" -ForegroundColor Yellow
Write-Host "3. Enjoy your configured PowerShell environment!" -ForegroundColor Yellow
