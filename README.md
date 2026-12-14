# Massacote

Escolha um mascote para ler os avisos do Codex no Mac. O app também pode tocar sons e mostrar notificações. Requer macOS 15 ou posterior.

| Evento | CLI | Som original | Canais de fábrica |
| --- | --- | --- | --- |
| Tarefa concluída | `concluido` | Órbita · três notas ascendentes | Som e fala |
| Erro | `erro` | Fratura · duas notas graves descendentes | Som e notificação |
| Bloqueio | `bloqueado` | Farol · dois chamados espaçados | Som, fala e notificação |
| Atenção (warning) | `atencao` | Sinal · duas notas curtas com timbre de palheta | Som e notificação |
| Alerta urgente | `alerta` | Disparo · três pulsos ascendentes | Som, fala e notificação |
| Aviso | `aviso` | Onda · duas notas suaves | Fala e notificação |

A interface também oferece **Brisa**, um arpejo suave. Escolha qualquer som para cada evento, ajuste o volume dos sons e use **Mascote** no menu lateral para escolher a voz de todos os avisos. Clique em **Ouvir exemplo** para escutar a seleção. O botão de reprodução toca apenas o som selecionado. **Testar evento** dispara os canais habilitados naquele evento.

## Compilar e instalar

Com as ferramentas de linha de comando do Xcode e Python 3.10 ou posterior disponíveis:

```sh
bash Scripts/build-app.sh
bash Scripts/install.sh
open "$HOME/Applications/Massacote.app"
```

O app compilado fica em `dist/Massacote.app`. O instalador coloca uma cópia em `~/Applications` e cria o comando em `~/.local/bin/massacote`. Encerre o app pela barra de menus antes de atualizar.

No ícone de pata do Massacote na barra de menus, escolha **Configurações…** para abrir a janela. O Massacote aparece no Dock enquanto a janela está aberta. Ao fechá-la, o app volta para a barra de menus e continua recebendo avisos. A CLI inicia o app em segundo plano quando necessário.

O macOS pode pedir autorização para enviar notificações ao abrir as configurações do Massacote. Se você já tiver recusado o pedido, use **Abrir Ajustes** em um evento com o canal **Notificação** ligado. O macOS gerencia os banners e os modos de Foco.

Na primeira abertura, escolha um mascote e clique em **Continuar** para abrir a aba **Integração**. Cada mascote usa uma voz em português do Brasil do macOS, conforme as vozes disponíveis. Para trocar ou ouvir uma amostra, abra **Configurações… → Mascote** e use **Testar mascote**. O personagem aparece sobre os outros apps e anima a boca enquanto lê o aviso.

## Usar com agentes de terminal

Em **Integração**, escolha **Todos os projetos** ou **Apenas este projeto**. Clique em **Copiar prompt** e cole no chat do Codex, Claude Code ou outro agente de terminal. Para configurar um projeto específico, abra o chat na pasta desse projeto. O prompt pede que o agente verifique a CLI e salve as instruções no escopo escolhido.

No Codex e no Claude Code locais, o prompt também configura o hook `UserPromptSubmit`, que acrescenta um lembrete silencioso a cada solicitação. O agente usa a CLI quando precisa de uma resposta, decisão ou ação sua, ou quando entrega uma tarefa concluída e verificada. Cada mensagem inclui o projeto ou a tarefa e o resultado ou a ação esperada. Início de tarefa e andamento de rotina ficam no chat. No Codex, revise e confie no hook em `/hooks` na CLI.

```sh
~/.local/bin/massacote concluido --mensagem "A migração terminou e os testes passaram."
~/.local/bin/massacote bloqueado --mensagem "Preciso que você confira a configuração."
~/.local/bin/massacote atencao --mensagem "Há um aviso de depreciação no build."
~/.local/bin/massacote alerta --fala --notificacao --mensagem "Preciso que você verifique a execução agora."
printf '%s\n' 'A compilação falhou.' 'O log está disponível para revisão.' |
  ~/.local/bin/massacote erro --mensagem -
```

Cada comando usa os canais do evento configurados na interface. Ao passar `--som`, `--fala` ou `--notificacao`, o comando usa os canais indicados para aquela mensagem. Use `--titulo` para personalizar o título do banner.

A confirmação `Enfileirado` indica que o evento foi gravado na fila local. O app entrega os canais configurados em seguida. Mensagens e preferências ficam no Mac, e a fala usa as vozes do sistema.

A tela **Histórico** mostra os eventos que chegaram pela CLI, com data, hora, título e mensagem. Os registros ficam no Mac em `~/Library/Application Support/Massacote/History` e continuam disponíveis após reabrir o app. O botão **Testar evento** serve para prévia e não gera um registro.
