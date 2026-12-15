<#
.SYNOPSIS
    Abre o JARVIS do estúdio: garante o Ollama ligado e abre a interface.
    O atalho "JARVIS" da Área de Trabalho chama este arquivo.
#>
$ErrorActionPreference = 'Stop'
$src = Split-Path -Parent $PSScriptRoot

function Update-PathFromRegistry {
    $m = [System.Environment]::GetEnvironmentVariable('Path', 'Machine')
    $u = [System.Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = [System.Environment]::ExpandEnvironmentVariables("$m;$u")
}
Update-PathFromRegistry

# Variáveis do JARVIS (gravadas pelo instalador) para esta janela.
foreach ($name in @('OPENJARVIS_CLAUDE_WORKSPACE', 'OPENJARVIS_CLAUDE_SETTING_SOURCES',
        'OPENJARVIS_CLAUDE_PERMISSION_MODE', 'OPENJARVIS_CLAUDE_ALLOWED_TOOLS',
        'OPENJARVIS_CLAUDE_APPEND_PROMPT_FILE', 'OPENJARVIS_CLAUDE_CONTINUE',
        'OPENJARVIS_CLAUDE_TIMEOUT', 'OPENJARVIS_CLAUDE_MAX_TURNS')) {
    $v = [System.Environment]::GetEnvironmentVariable($name, 'User')
    if ($v) { Set-Item -Path "Env:$name" -Value $v }
}

Write-Host 'JARVIS: ligando os sistemas...' -ForegroundColor Cyan

$ollama = (Get-Command ollama -ErrorAction SilentlyContinue).Source
if ($ollama) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { & $ollama list 2>&1 | Out-Null } finally { $ErrorActionPreference = $old }
    if ($LASTEXITCODE -ne 0) {
        Start-Process -FilePath $ollama -ArgumentList 'serve' -WindowStyle Hidden
        Start-Sleep -Seconds 3
    }
} else {
    Write-Host 'Ollama não encontrado. Rode o instalador de novo.' -ForegroundColor Yellow
}

$uv = (Get-Command uv -ErrorAction SilentlyContinue).Source
if (-not $uv) {
    $uvLocal = Join-Path $env:USERPROFILE '.local\bin\uv.exe'
    if (Test-Path $uvLocal) { $uv = $uvLocal } else {
        Write-Host 'uv não encontrado. Rode o instalador de novo.' -ForegroundColor Red
        Read-Host 'Pressione Enter para fechar'
        exit 1
    }
}

Push-Location $src
try {
    & $uv run --extra desktop --extra voice jarvis gui
} finally {
    Pop-Location
}
