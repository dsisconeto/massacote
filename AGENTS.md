# Comandos de shell

Em ambientes que usam RTK, siga as instruções locais da ferramenta ao executar comandos de shell.

# Avisos locais ao usuário

Quando a CLI estiver instalada em `~/.local/bin/massacote`, use-a para avisar o usuário durante o trabalho. Passe uma frase curta em português com `--mensagem` e preserve os canais escolhidos no app.

- `concluido` ao terminar e verificar a tarefa.
- `erro` quando uma falha impedir a execução.
- `bloqueado` quando precisar de uma decisão ou ação do usuário para seguir.
- `atencao` para um risco que permita continuar.
- `alerta` para algo urgente.
- `aviso` para uma atualização que o usuário precise conhecer.

Exemplo: `rtk proxy ~/.local/bin/massacote concluido --mensagem "Terminei a implementação e verifiquei o build."`

# Releases do Massacote

Quando o usuário pedir para fazer uma release neste projeto, siga a skill `massacote-release` em `.agents/skills/massacote-release/SKILL.md`.
