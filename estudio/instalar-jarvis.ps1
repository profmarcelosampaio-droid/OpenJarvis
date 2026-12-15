<#
.SYNOPSIS
    Instala o JARVIS do estúdio no Windows: OpenJarvis (corpo, voz e
    interface) + Claude Code (cérebro, dentro do repositório do estúdio).

.DESCRIPTION
    Uso (PowerShell comum, sem precisar de administrador):

      $f="$env:TEMP\instalar-jarvis.ps1"; irm https://raw.githubusercontent.com/profmarcelosampaio-droid/OpenJarvis/main/estudio/instalar-jarvis.ps1 -OutFile $f; powershell -ExecutionPolicy Bypass -File $f

    Ou, com o arquivo baixado:

      powershell -ExecutionPolicy Bypass -File instalar-jarvis.ps1 [-EstudioDir C:\caminho] [-Force]

    Etapas:
      1. Instalador oficial do OpenJarvis, apontado para este fork
         (Python, git, uv, ferramentas de compilação, Ollama e modelo de partida).
      2. Voz em português (Kokoro) e microfone (faster-whisper).
      3. Node.js e Claude Code (login na sua conta do Claude).
      4. Repositório do estúdio (usa o existente ou clona).
      5. Configuração do JARVIS e variáveis de ambiente.
      6. Atalho "JARVIS" na Área de Trabalho.

    Pode ser executado de novo sem problema: o que já está pronto é mantido.
#>
[CmdletBinding()]
param(
    [string] $EstudioDir = '',
    [string] $EstudioRepo = 'https://github.com/profmarcelosampaio-droid/Sampaio-estudio-.git',
    [switch] $Force
)
$ErrorActionPreference = 'Stop'

$Fork = 'https://github.com/profmarcelosampaio-droid/OpenJarvis.git'
$Raw  = 'https://raw.githubusercontent.com/profmarcelosampaio-droid/OpenJarvis/main'

function Info ($m) { Write-Host "[JARVIS] $m" -ForegroundColor Cyan }
function Ok   ($m) { Write-Host "[  ok  ] $m" -ForegroundColor Green }
function Warn ($m) { Write-Host "[atenção] $m" -ForegroundColor Yellow }
function Fail ($m) {
    Write-Host "[ erro ] $m" -ForegroundColor Red
    Write-Host '         O registro completo está em jarvis-instalacao.txt, na Área de Trabalho.' -ForegroundColor Yellow
    try { Stop-Transcript | Out-Null } catch { }
    throw [System.InvalidOperationException]::new([string] $m)
}
function Update-PathFromRegistry {
    $m = [System.Environment]::GetEnvironmentVariable('Path', 'Machine')
    $u = [System.Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = [System.Environment]::ExpandEnvironmentVariables("$m;$u")
}
# Programas externos (git, npm, winget) escrevem progresso no canal de erro;
# no PowerShell 5.1, com o modo "parar no erro", isso derrubaria o script.
function Invoke-Native ([scriptblock] $Block) {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & $Block } finally { $ErrorActionPreference = $old }
}
function Install-Winget ($id) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { return $false }
    Info "  Instalando $id (winget)..."
    Invoke-Native { & winget install --id $id --silent --accept-source-agreements --accept-package-agreements 2>&1 | Out-Null }
    Update-PathFromRegistry
    return ($LASTEXITCODE -eq 0)
}

# Registro completo da instalação na Área de Trabalho (para diagnóstico).
$logFile = Join-Path ([System.Environment]::GetFolderPath('Desktop')) 'jarvis-instalacao.txt'
try { Start-Transcript -Path $logFile -Force | Out-Null } catch { }

Write-Host ''
Write-Host '  J A R V I S   ·   instalação do estúdio' -ForegroundColor Red
Write-Host '  Leva de 15 a 40 minutos na primeira vez (downloads grandes).' -ForegroundColor DarkGray
Write-Host ''

# ---------------------------------------------------------------------------
# 1. OpenJarvis (instalador oficial, a partir deste fork)
# ---------------------------------------------------------------------------
$installRoot = if ($env:OPENJARVIS_HOME) { $env:OPENJARVIS_HOME } else { Join-Path $env:LOCALAPPDATA 'OpenJarvis' }
$src = Join-Path $installRoot 'src'

# ---------------------------------------------------------------------------
# Preparação: ferramentas de compilação do Visual Studio (C++)
# O OpenJarvis compila uma extensão nativa e para sem elas. Instalamos sozinhos.
# ---------------------------------------------------------------------------
function Test-MsvcLinker {
    if (-not ${env:ProgramFiles(x86)}) { return $false }
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path -LiteralPath $vswhere)) { return $false }
    $found = Invoke-Native { & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -find 'VC\Tools\MSVC\**\bin\Host*\*\link.exe' 2>$null }
    foreach ($l in @($found)) { if ($l -and (Test-Path -LiteralPath $l -PathType Leaf)) { return $true } }
    return $false
}
Info 'Preparação: ferramentas de compilação do Visual Studio...'
if (Test-MsvcLinker) {
    Ok 'Ferramentas de compilação presentes'
} else {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Fail 'Falta o winget. Atualize o "Instalador de Aplicativos" na Microsoft Store e rode de novo.'
    }
    Warn 'Instalando as ferramentas de compilação do Visual Studio (2 a 6 GB; de 10 a 30 minutos).'
    Warn 'O Windows vai pedir permissão de administrador: clique em SIM.'
    Invoke-Native {
        & winget install --id Microsoft.VisualStudio.2022.BuildTools --silent --accept-source-agreements --accept-package-agreements --override '--wait --quiet --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended' 2>&1 | Out-Host
    }
    # O winget pode devolver o controle enquanto o instalador do Visual Studio
    # ainda trabalha em segundo plano. Esperamos até ele terminar (máx. 45 min).
    $vsProcs = 'setup', 'vs_installer', 'vs_installershell', 'vs_setup_bootstrapper', 'vs_buildtools', 'vs_bootstrapper'
    $deadline = (Get-Date).AddMinutes(45)
    $idleSince = $null
    while (-not (Test-MsvcLinker) -and (Get-Date) -lt $deadline) {
        $busy = Get-Process -Name $vsProcs -ErrorAction SilentlyContinue
        if ($busy) { $idleSince = $null }
        elseif (-not $idleSince) { $idleSince = Get-Date }
        elseif (((Get-Date) - $idleSince).TotalMinutes -ge 3) { break }
        Info '  Aguardando o instalador do Visual Studio terminar...'
        Start-Sleep -Seconds 20
    }
    if (-not (Test-MsvcLinker)) {
        Fail 'As ferramentas de compilação não terminaram de instalar. Reinicie o computador e rode este instalador de novo.'
    }
    Ok 'Ferramentas de compilação instaladas'
}

Info 'Etapa 1 de 6: OpenJarvis (Python, uv, Ollama e modelo de partida)...'
$env:OPENJARVIS_REPO_URL = $Fork
$env:OPENJARVIS_SKIP_SERVICE = '1'
if ($Force) { $env:OPENJARVIS_FORCE = '1' }
$official = Join-Path $env:TEMP 'openjarvis-install.ps1'
$prev = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
try {
    Invoke-WebRequest -Uri "$Raw/deploy/windows/install.ps1" -OutFile $official -UseBasicParsing
} finally { $ProgressPreference = $prev }
Invoke-Native { & powershell -NoProfile -ExecutionPolicy Bypass -File $official -SkipService 2>&1 | Out-Host }
if ($LASTEXITCODE -ne 0) {
    Fail 'O instalador do OpenJarvis parou. Mande para o Claude o arquivo jarvis-instalacao.txt da Área de Trabalho.'
}
Update-PathFromRegistry

# Garante que a cópia local é deste fork e está atualizada.
$git = (Get-Command git -ErrorAction SilentlyContinue).Source
$origin = Invoke-Native { & $git -C $src remote get-url origin 2>$null }
if ($origin -and $origin -notmatch 'profmarcelosampaio-droid/OpenJarvis') {
    Warn "A cópia em $src vinha de $origin; apontando para o fork do estúdio."
    & $git -C $src remote set-url origin $Fork
}
Invoke-Native {
    & $git -C $src fetch origin main 2>&1 | Out-Null
    & $git -C $src checkout main 2>&1 | Out-Null
    & $git -C $src pull --ff-only origin main 2>&1 | Out-Host
}
if ($LASTEXITCODE -ne 0) { Warn 'Não consegui atualizar a cópia local; sigo com a versão atual.' }
Ok "OpenJarvis em $src"

$uv = (Get-Command uv -ErrorAction SilentlyContinue).Source
if (-not $uv) { $uv = Join-Path $env:USERPROFILE '.local\bin\uv.exe' }

# ---------------------------------------------------------------------------
# 2. Voz em português e microfone
# ---------------------------------------------------------------------------
Info 'Etapa 2 de 6: voz em português (Kokoro) e microfone (faster-whisper)...'
Push-Location $src
try {
    Invoke-Native { & $uv sync --extra desktop --extra voice --group desktop-native 2>&1 | Out-Host }
    if ($LASTEXITCODE -ne 0) { Fail 'Falha ao instalar a voz e o microfone (uv sync).' }
} finally { Pop-Location }
Ok 'Voz e microfone prontos'

# ---------------------------------------------------------------------------
# 3. Node.js e Claude Code
# ---------------------------------------------------------------------------
Info 'Etapa 3 de 6: Node.js e Claude Code...'
function Get-NodeMajor {
    $n = Get-Command node -ErrorAction SilentlyContinue
    if (-not $n) { return 0 }
    $v = (& $n.Source --version) -replace '^v', ''
    return [int]($v.Split('.')[0])
}
if ((Get-NodeMajor) -lt 22) {
    $null = Install-Winget 'OpenJS.NodeJS.LTS'
    if ((Get-NodeMajor) -lt 22) { Fail 'Instale o Node.js 22 ou mais novo (https://nodejs.org) e rode este instalador de novo.' }
}
Ok "Node.js $(& node --version)"

if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
    Info '  Instalando o Claude Code...'
    Invoke-Native { & npm install -g @anthropic-ai/claude-code 2>&1 | Out-Null }
    Update-PathFromRegistry
}
if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
    Fail 'Não consegui instalar o Claude Code. Rode "npm install -g @anthropic-ai/claude-code" e depois este instalador de novo.'
}
Ok 'Claude Code instalado'

$cred = Join-Path $env:USERPROFILE '.claude\.credentials.json'
if (-not (Test-Path $cred)) {
    Write-Host ''
    Warn 'Falta entrar na sua conta do Claude (é ela que o JARVIS usa para pensar).'
    Write-Host '  Vai abrir uma janela do Claude Code. Nela:' -ForegroundColor White
    Write-Host '    1) escolha entrar com a conta do Claude (Pro/Max) e conclua no navegador;' -ForegroundColor White
    Write-Host '    2) quando aparecer a caixa de conversa, digite /exit e pressione Enter.' -ForegroundColor White
    Start-Process -FilePath 'powershell' -ArgumentList '-NoExit', '-Command', 'claude' | Out-Null
    Read-Host '  Depois de entrar na conta, volte aqui e pressione Enter'
    if (-not (Test-Path $cred)) { Warn 'Não encontrei o login salvo. Se o JARVIS disser que não está autenticado, abra o PowerShell, rode "claude" e entre na conta.' }
}
Ok 'Conta do Claude'

# ---------------------------------------------------------------------------
# 4. Repositório do estúdio
# ---------------------------------------------------------------------------
Info 'Etapa 4 de 6: repositório do estúdio...'
if (-not $EstudioDir) { $EstudioDir = [System.Environment]::GetEnvironmentVariable('OPENJARVIS_CLAUDE_WORKSPACE', 'User') }
if (-not $EstudioDir) {
    $sugestao = Join-Path $env:USERPROFILE 'Sampaio-estudio-'
    $resp = Read-Host "  Pasta do repositório do estúdio [Enter = $sugestao]"
    $EstudioDir = if ($resp) { $resp.Trim('"', ' ') } else { $sugestao }
}
if (Test-Path (Join-Path $EstudioDir '.git')) {
    Ok "Usando o repositório em $EstudioDir"
} else {
    Info "  Clonando o repositório do estúdio em $EstudioDir (o GitHub pode pedir login no navegador)..."
    Invoke-Native { & $git clone $EstudioRepo $EstudioDir 2>&1 | Out-Host }
    if ($LASTEXITCODE -ne 0) { Fail "Não consegui clonar $EstudioRepo. Confira o login no GitHub e rode de novo." }
    Ok "Repositório clonado em $EstudioDir"
}

# ---------------------------------------------------------------------------
# 5. Configuração e variáveis
# ---------------------------------------------------------------------------
Info 'Etapa 5 de 6: configuração do JARVIS...'
$cfgDir = Join-Path $env:USERPROFILE '.openjarvis'
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
$cfg = Join-Path $cfgDir 'config.toml'
if ((Test-Path $cfg) -and -not ((Get-Content $cfg -Raw) -match 'JARVIS do Estúdio')) {
    $backup = "$cfg.antes-do-jarvis-$(Get-Date -Format yyyyMMdd-HHmm)"
    Copy-Item $cfg $backup
    Warn "Configuração anterior guardada em $backup"
}
Copy-Item (Join-Path $src 'estudio\config.toml') $cfg -Force

$persona = Join-Path $EstudioDir 'jarvis\persona.md'
if (-not (Test-Path $persona)) { $persona = Join-Path $src 'estudio\persona-modelo.md' }

$vars = [ordered]@{
    'OPENJARVIS_CLAUDE_WORKSPACE'          = $EstudioDir
    'OPENJARVIS_CLAUDE_SETTING_SOURCES'    = 'user,project,local'
    'OPENJARVIS_CLAUDE_PERMISSION_MODE'    = 'acceptEdits'
    'OPENJARVIS_CLAUDE_ALLOWED_TOOLS'      = 'Read,Write,Edit,MultiEdit,Glob,Grep,Bash,WebFetch,WebSearch,Skill,Task,TodoWrite,NotebookEdit'
    'OPENJARVIS_CLAUDE_APPEND_PROMPT_FILE' = $persona
    'OPENJARVIS_CLAUDE_CONTINUE'           = '1'
    'OPENJARVIS_CLAUDE_TIMEOUT'            = '3600'
    'OPENJARVIS_CLAUDE_MAX_TURNS'          = '200'
}
foreach ($k in $vars.Keys) {
    [System.Environment]::SetEnvironmentVariable($k, $vars[$k], 'User')
    Set-Item -Path "Env:$k" -Value $vars[$k]
}
Ok "Configuração em $cfg; persona: $persona"

# ---------------------------------------------------------------------------
# 6. Atalho na Área de Trabalho
# ---------------------------------------------------------------------------
Info 'Etapa 6 de 6: atalho na Área de Trabalho...'
$desktop = [System.Environment]::GetFolderPath('Desktop')
$lnk = Join-Path $desktop 'JARVIS.lnk'
$shell = New-Object -ComObject WScript.Shell
$s = $shell.CreateShortcut($lnk)
$s.TargetPath = (Get-Command powershell).Source
$s.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Minimized -File `"$(Join-Path $src 'estudio\iniciar-jarvis.ps1')`""
$s.WorkingDirectory = $src
$icon = Join-Path $src 'frontend\src-tauri\icons\icon.ico'
if (Test-Path $icon) { $s.IconLocation = $icon }
$s.Description = 'JARVIS do estúdio'
$s.Save()
Ok "Atalho criado: $lnk"

Write-Host ''
Write-Host '  Tudo pronto. Dê dois cliques no atalho JARVIS da Área de Trabalho.' -ForegroundColor Green
Write-Host '  Na primeira abertura, a interface instala o que falta e pode levar alguns minutos.' -ForegroundColor DarkGray
Write-Host '  Para ouvir as respostas: Configurações da interface > Voz > ligar a saída de voz e a reprodução automática.' -ForegroundColor DarkGray
Write-Host ''
try { Stop-Transcript | Out-Null } catch { }
