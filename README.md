# Pulso

App nativo em SwiftUI para o Codex enviar mensagens faladas, sons e notificações no Mac. Requer macOS 15 ou posterior.

| Evento | CLI | Som original | Canais de fábrica |
| --- | --- | --- | --- |
| Tarefa concluída | `concluido` | Órbita · três notas ascendentes | Som e fala |
| Erro | `erro` | Fratura · duas notas graves descendentes | Som e notificação |
| Bloqueio | `bloqueado` | Farol · dois chamados espaçados | Som, fala e notificação |
| Atenção (warning) | `atencao` | Sinal · duas notas curtas com timbre de palheta | Som e notificação |
| Alerta urgente | `alerta` | Pulso · três pulsos ascendentes | Som, fala e notificação |
| Aviso | `aviso` | Onda · duas notas suaves | Fala e notificação |

A interface também oferece **Brisa**, um arpejo suave. Escolha qualquer som para cada evento, ajuste o volume dos sons e use **Voz** no menu lateral para escolher a voz de todos os avisos. Clique em **Ouvir exemplo** para escutar a seleção. O botão de reprodução toca apenas o som selecionado. **Testar evento** dispara os canais habilitados naquele evento.

## Compilar e instalar

Com as ferramentas de linha de comando do Xcode e Python 3.10 ou posterior disponíveis:

```sh
bash Scripts/build-app.sh
bash Scripts/install.sh
open "$HOME/Applications/Pulso.app"
```

O app compilado fica em `dist/Pulso.app`. O instalador coloca uma cópia em `~/Applications` e cria o comando em `~/.local/bin/pulso`. Encerre o app pela barra de menus antes de atualizar.

Ao abrir a janela do Pulso pela primeira vez, o macOS pede autorização para enviar notificações. Se você já tiver recusado o pedido, use **Abrir Ajustes** em um evento com o canal **Notificação** ligado. O macOS gerencia os banners e os modos de Foco. Fechar a janela mantém o app na barra de menus. A CLI inicia o app em segundo plano quando necessário.

## Usar com o Codex

Em **Integração com Codex**, copie as instruções para um chat ou para o `AGENTS.md` dos projetos em que deseja receber avisos. A CLI é uma integração local que o Codex pode chamar diretamente pelo terminal.

```sh
~/.local/bin/pulso concluido --mensagem "A migração terminou e os testes passaram."
~/.local/bin/pulso bloqueado --mensagem "Preciso que você confira a configuração."
~/.local/bin/pulso atencao --mensagem "Há um aviso de depreciação no build."
~/.local/bin/pulso alerta --fala --notificacao --mensagem "Preciso que você verifique a execução agora."
printf '%s\n' 'A compilação falhou.' 'O log está disponível para revisão.' |
  ~/.local/bin/pulso erro --mensagem -
```

Cada comando usa os canais do evento configurados na interface. Ao passar `--som`, `--fala` ou `--notificacao`, o comando usa os canais indicados para aquela mensagem. Use `--titulo` para personalizar o título do banner.

A confirmação `Enfileirado` indica que o evento foi gravado na fila local. O app entrega os canais configurados em seguida. Mensagens e preferências ficam no Mac, e a fala usa as vozes do sistema.

A tela **Histórico** mostra os eventos que chegaram pela CLI, com data, hora, título e mensagem. Os registros ficam no Mac em `~/Library/Application Support/Pulso/History` e continuam disponíveis após reabrir o app. O botão **Testar evento** serve para prévia e não gera um registro.
