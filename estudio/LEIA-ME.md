# JARVIS do estúdio

Assistente pessoal no seu computador, com voz, que trabalha de verdade dentro do repositório do estúdio.

- **Corpo: OpenJarvis.** Fornece o aplicativo, o microfone (transcrição local, em português), a voz de resposta (Kokoro, português do Brasil), o histórico de conversas e, se o senhor quiser, as mensagens pelo Telegram.
- **Cérebro: Claude Code.** Usa a sua conta do Claude e trabalha na pasta do estúdio com o `CLAUDE.md`, as skills, os agentes e a memória de lá. Consegue conversar, consultar o que já foi feito e produzir: slides, posts, documentos e código.

```
você fala ─► microfone (local) ─► OpenJarvis ─► Claude Code no repositório do estúdio
                                                      │  CLAUDE.md · skills · agentes · memória
você ouve ◄─ voz pt-BR (local) ◄─ resposta ◄──────────┘
```

## O que precisa
- Windows 10 (1809+) ou 11, com cerca de 15 GB livres.
- Conta do Claude com Claude Code (plano Pro ou Max). É ela que o JARVIS usa para pensar; não há cobrança extra por API.
- Acesso ao repositório do estúdio no GitHub.
- Placa de vídeo ajuda no microfone, mas não é obrigatória.

## Instalar (uma vez)
Abra o **PowerShell** (menu Iniciar → digite PowerShell) e cole:

```powershell
$f="$env:TEMP\instalar-jarvis.ps1"; irm https://raw.githubusercontent.com/profmarcelosampaio-droid/OpenJarvis/main/estudio/instalar-jarvis.ps1 -OutFile $f; powershell -ExecutionPolicy Bypass -File $f
```

O instalador faz tudo sozinho e para quando precisar do senhor:
1. **Ferramentas de compilação do Visual Studio:** se faltarem, ele mostra o comando para instalá-las (download grande). Instale e rode o instalador de novo.
2. **Login no Claude:** abre uma janela do Claude Code. Entre com a sua conta, digite `/exit` e volte.
3. **Pasta do estúdio:** pergunta onde está o repositório. Se não existir, clona; o GitHub pode pedir login no navegador.

No fim, aparece o atalho **JARVIS** na Área de Trabalho.

## Usar
1. Dê dois cliques em **JARVIS**. Na primeira vez, a interface termina de se preparar (alguns minutos) e abre no navegador.
2. Para ouvir as respostas, vá em **Configurações → Voz** e ligue a saída de voz e a reprodução automática.
3. Fale pelo microfone ou escreva. Exemplos:
   - "Bom dia, Jarvis. O que está pendente?"
   - "Onde está o carrossel do EAGS?"
   - "Revise o português da aula 3 de Matemática."
   - "Monte um carrossel sobre crase no padrão do @."

A conversa continua de uma mensagem para outra. Tarefas grandes podem levar alguns minutos: ele responde quando terminar.

## O que ele pode e não pode fazer
- **Pode:** ler e editar arquivos na pasta do estúdio, rodar comandos, pesquisar na internet e usar as skills e os agentes do repositório. Segue o `CLAUDE.md` (português, marcas, commit e push do essencial).
- **Não pode por conta própria:** usar conectores pagos (Creative Claw, ElevenLabs e outros) nem ferramentas fora da lista liberada. Essas chamadas são recusadas automaticamente, então nada de crédito gasto sem o senhor pedir numa sessão normal do Claude Code.
- Tudo roda no seu computador. Só as perguntas ao Claude saem para a Anthropic. As estatísticas de uso do OpenJarvis ficam desligadas.

## Telegram (opcional)
Para falar com o JARVIS pelo celular:
1. Crie um bot no @BotFather e copie o token.
2. Em `%USERPROFILE%\.openjarvis\config.toml`, preencha `[channel.telegram]` com o token e o seu número de chat, e mude `[channel] enabled = true`.
3. Feche e abra o JARVIS.

## Atualizar
Rode o mesmo comando de instalação: ele atualiza o que mudou e mantém o resto.

## Problemas comuns
| Sintoma | O que fazer |
|---|---|
| "Claude Code agent failed … not logged in" | Abra o PowerShell, rode `claude`, entre na conta e digite `/exit`. |
| "No inference engine available" | O Ollama não ligou: abra o aplicativo Ollama ou rode `ollama serve`. |
| Não ouço a resposta | Configurações → Voz: ligue a saída de voz e a reprodução automática. |
| Demora muito | Tarefas grandes levam minutos; o limite é de 1 hora por pedido. |

## Configuração (variáveis gravadas pelo instalador)
| Variável | Valor | Para quê |
|---|---|---|
| `OPENJARVIS_CLAUDE_WORKSPACE` | pasta do estúdio | onde o Claude trabalha |
| `OPENJARVIS_CLAUDE_SETTING_SOURCES` | `user,project,local` | carrega CLAUDE.md, skills e agentes |
| `OPENJARVIS_CLAUDE_PERMISSION_MODE` | `acceptEdits` | edita arquivos sem pedir confirmação |
| `OPENJARVIS_CLAUDE_ALLOWED_TOOLS` | lista de ferramentas | o que ele pode usar sozinho |
| `OPENJARVIS_CLAUDE_APPEND_PROMPT_FILE` | `jarvis\persona.md` do estúdio | personalidade e regras do JARVIS |
| `OPENJARVIS_CLAUDE_CONTINUE` | `1` | mantém o fio da conversa |
| `OPENJARVIS_CLAUDE_TIMEOUT` | `3600` | até 1 hora por pedido |
| `OPENJARVIS_CLAUDE_MAX_TURNS` | `200` | passos por pedido |

A persona pessoal fica no repositório privado do estúdio (`jarvis/persona.md`). Este fork é público e leva só o modelo genérico (`persona-modelo.md`).
