# ============================================================
# PAULITECH PULSE TOOLKIT - APP DEBLOAT
# Version: 0.1.0 Alpha
# Target: Windows 11 x64
# Purpose: Remove selected optional inbox apps (Appx)
# ============================================================

$ErrorActionPreference = "Continue"

$PulseTitle = "PAULITECH PULSE TOOLKIT"
$LogRoot = Join-Path $env:SystemDrive "PAULITECH-PULSE\Logs"

# --- Require elevated PowerShell ---
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "`nAbra o PowerShell como ADMINISTRADOR e execute novamente." -ForegroundColor Red
    return
}

# --- App lists ---
# Level 1: common optional apps. These are app packages, not Windows core components.
$Level1 = @(
    "Clipchamp.Clipchamp",
    "Microsoft.BingNews",
    "Microsoft.BingWeather",
    "Microsoft.MicrosoftSolitaireCollection",
    "Microsoft.WindowsFeedbackHub",
    "Microsoft.GetHelp",
    "Microsoft.Getstarted",
    "Microsoft.People",
    "Microsoft.WindowsMaps",
    "Microsoft.MicrosoftOfficeHub",
    "Microsoft.Microsoft3DViewer",
    "Microsoft.MSPaint3D",
    "Microsoft.MixedReality.Portal",
    "MicrosoftCorporationII.MicrosoftFamily",
    "MicrosoftTeams",
    "MSTeams",
    "Microsoft.DevHome",
    "Microsoft.Todos",
    "Microsoft.ZuneMusic",
    "Microsoft.ZuneVideo"
)

# Level 2: optional features/apps; remove only if you do not use them.
$Level2 = @(
    "Microsoft.OneDrive",                    # Cloud sync
    "Microsoft.Windows.Photos",              # Photos app
    "Microsoft.YourPhone",                   # Phone Link
    "MicrosoftWindows.Client.WebExperience",  # Widgets / Web Experience
    "Microsoft.Copilot",                     # Copilot app (package name varies)
    "Microsoft.OutlookForWindows",            # New Outlook
    "Microsoft.XboxApp",                     # Xbox app
    "Microsoft.GamingApp",                   # Xbox / Game Pass app
    "Microsoft.XboxGamingOverlay",           # Game Bar overlay
    "Microsoft.Xbox.TCUI",
    "Microsoft.XboxGameOverlay",
    "Microsoft.XboxIdentityProvider",
    "Microsoft.XboxSpeechToTextOverlay"
)

function Show-Banner {
    Clear-Host
    Write-Host "============================================================" -ForegroundColor Blue
    Write-Host "              PAULITECH PULSE TOOLKIT                       " -ForegroundColor Cyan
    Write-Host "                  APP DEBLOAT v0.1.0                        " -ForegroundColor Blue
    Write-Host "============================================================" -ForegroundColor Blue
    Write-Host "Windows 11 | Debloat controlado | PowerShell" -ForegroundColor DarkGray
    Write-Host ""
}

function Get-PulseTargets {
    param([string[]]$Patterns)

    $found = @()

    foreach ($pattern in $Patterns) {
        $installed = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like $pattern }

        foreach ($app in $installed) {
            $found += [PSCustomObject]@{
                Name = $app.Name
                PackageFullName = $app.PackageFullName
                Type = "Installed"
            }
        }

        $provisioned = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like $pattern }

        foreach ($app in $provisioned) {
            $found += [PSCustomObject]@{
                Name = $app.DisplayName
                PackageFullName = $app.PackageName
                Type = "Provisioned"
            }
        }
    }

    return $found | Sort-Object PackageFullName -Unique
}

function Show-Targets {
    param(
        [string]$Label,
        [string[]]$Patterns
    )

    Write-Host "`n--- $Label ---" -ForegroundColor Cyan
    $targets = @(Get-PulseTargets -Patterns $Patterns)

    if ($targets.Count -eq 0) {
        Write-Host "Nenhum pacote correspondente encontrado." -ForegroundColor DarkGray
    }
    else {
        $targets | Select-Object Name, Type | Format-Table -AutoSize
        Write-Host ("Encontrados: {0} registro(s)" -f $targets.Count) -ForegroundColor Yellow
    }

    return $targets
}

function Invoke-PulseRemoval {
    param(
        [string]$Label,
        [string[]]$Patterns
    )

    $targets = @(Get-PulseTargets -Patterns $Patterns)
    Write-Host "`n[$Label] Encontrados $($targets.Count) registro(s)." -ForegroundColor Cyan

    if ($targets.Count -eq 0) {
        Write-Host "Nada para remover." -ForegroundColor Green
        return
    }

    $targets | Select-Object Name, Type | Format-Table -AutoSize

    $confirm = Read-Host "Digite PULSE para confirmar a remocao de $Label"
    if ($confirm -cne "PULSE") {
        Write-Host "Cancelado; nada foi removido nesta etapa." -ForegroundColor Yellow
        return
    }

    foreach ($pattern in $Patterns) {
        # Remove package from existing user profiles where supported.
        $installed = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like $pattern }

        foreach ($app in $installed) {
            try {
                Write-Host "Removendo app instalado: $($app.Name)" -ForegroundColor Yellow
                Remove-AppxPackage -Package $app.PackageFullName -AllUsers -ErrorAction Stop
                Write-Host "OK: $($app.Name)" -ForegroundColor Green
            }
            catch {
                Write-Host "Nao removido (pode ser protegido/dependencia): $($app.Name) — $($_.Exception.Message)" -ForegroundColor DarkYellow
            }
        }

        # Remove provisioning so it is not installed for newly created profiles.
        $provisioned = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like $pattern }

        foreach ($app in $provisioned) {
            try {
                Write-Host "Retirando provisionamento: $($app.DisplayName)" -ForegroundColor Yellow
                Remove-AppxProvisionedPackage -Online -PackageName $app.PackageName -ErrorAction Stop | Out-Null
                Write-Host "OK: provisionamento removido" -ForegroundColor Green
            }
            catch {
                Write-Host "Provisionamento mantido: $($app.DisplayName) — $($_.Exception.Message)" -ForegroundColor DarkYellow
            }
        }
    }

    Write-Host "`nEtapa $Label finalizada. Reinicie e valide o sistema." -ForegroundColor Green
}

function Show-Menu {
    Show-Banner
    Write-Host "  [1] Simular Debloat Nivel 1 (lista segura)" -ForegroundColor White
    Write-Host "  [2] Simular Debloat Nivel 2 (opcionais)" -ForegroundColor White
    Write-Host "  [3] Executar Debloat Nivel 1" -ForegroundColor Green
    Write-Host "  [4] Executar Debloat Nivel 2" -ForegroundColor Yellow
    Write-Host "  [5] Executar Niveis 1 + 2 (agressivo)" -ForegroundColor Red
    Write-Host "  [6] Mostrar inventario de alvos dos dois niveis" -ForegroundColor Cyan
    Write-Host "  [0] Sair" -ForegroundColor DarkGray
    Write-Host ""
}

do {
    Show-Menu
    $choice = Read-Host "Escolha uma opcao"

    switch ($choice) {
        "1" {
            Show-Targets -Label "SIMULACAO NIVEL 1" -Patterns $Level1 | Out-Null
            Pause
        }
        "2" {
            Show-Targets -Label "SIMULACAO NIVEL 2" -Patterns $Level2 | Out-Null
            Pause
        }
        "3" {
            Invoke-PulseRemoval -Label "NIVEL 1" -Patterns $Level1
            Pause
        }
        "4" {
            Write-Host "`nNivel 2 pode remover recursos que voce utiliza (OneDrive, Fotos, Xbox, Widgets etc.)." -ForegroundColor Yellow
            Invoke-PulseRemoval -Label "NIVEL 2" -Patterns $Level2
            Pause
        }
        "5" {
            Write-Host "`nATENCAO: voce esta selecionando os dois niveis." -ForegroundColor Red
            Invoke-PulseRemoval -Label "NIVEL 1" -Patterns $Level1
            Invoke-PulseRemoval -Label "NIVEL 2" -Patterns $Level2
            Pause
        }
        "6" {
            Show-Targets -Label "NIVEL 1" -Patterns $Level1 | Out-Null
            Show-Targets -Label "NIVEL 2" -Patterns $Level2 | Out-Null
            Pause
        }
        "0" {
            Write-Host "Encerrando PAULITECH PULSE TOOLKIT." -ForegroundColor Cyan
        }
        default {
            Write-Host "Opcao invalida." -ForegroundColor Red
            Start-Sleep -Seconds 1
        }
    }
} while ($choice -ne "0")
