enum IntegrationScope: CaseIterable {
    case global
    case project

    var title: String {
        switch self {
        case .global: "Todos os projetos"
        case .project: "Apenas este projeto"
        }
    }

    var summary: String {
        switch self {
        case .global: "Configure o Massacote uma vez para as próximas sessões desse agente, em qualquer projeto."
        case .project: "Configure o Massacote só no projeto aberto na sessão do agente."
        }
    }

    private var setupInstructions: String {
        switch self {
        case .global:
            """
            Configure o Massacote nas instruções pessoais do agente que está executando este prompt, para valer em todos os meus projetos.
            No Codex, use AGENTS.md em CODEX_HOME (o padrão é ~/.codex) ou o AGENTS.override.md que já estiver ativo, e hooks.json no mesmo diretório. No Claude Code, use CLAUDE.md e settings.json em CLAUDE_CONFIG_DIR (o padrão é ~/.claude). Para outro agente, identifique o arquivo de instruções pessoais reconhecido por ele. Limite as alterações a esse escopo e preserve os arquivos dos projetos.
            """
        case .project:
            """
            Configure o Massacote nas instruções do projeto aberto nesta sessão. Identifique a raiz do projeto antes de editar.
            No Codex, use o AGENTS.md da raiz ou o AGENTS.override.md que já estiver ativo ali, e .codex/hooks.json na raiz. No Claude Code, use o CLAUDE.md do projeto, na raiz ou em .claude, seguindo a estrutura que o projeto já usa, e .claude/settings.local.json para o hook pessoal do projeto. Para outro agente, identifique o arquivo de instruções de projeto reconhecido por ele. Limite as alterações a esse projeto e preserve minhas instruções globais.
            """
        }
    }

    private static let hookExample = #"""
        {
          "hooks": {
            "UserPromptSubmit": [
              {
                "hooks": [
                  {
                    "type": "command",
                    "timeout": 5,
                    "command": "printf '%s\\n' 'Massacote: use a CLI somente quando precisar da atenção do usuário ou quando concluir uma tarefa e verificar o resultado. Envie um aviso por situação, com o nome do projeto ou da tarefa e o resultado ou a ação concreta. Início, andamento rotineiro e encerramento de rodada não geram avisos.'"
                  }
                ]
              }
            ]
          }
        }
        """#

    var prompt: String {
        """
        \(setupInstructions)

        1. Use sua ferramenta de terminal para localizar o Massacote e execute a ajuda antes de editar as instruções. Tente ~/.local/bin/massacote --help ou massacote --help se o comando estiver no PATH. Se for preciso, procure o executável em Massacote.app/Contents/MacOS/Massacote dentro de ~/Applications ou /Applications e rode o mesmo --help. Siga as convenções da sessão, como rtk proxy quando exigido. Se a CLI estiver indisponível, informe o que falta antes de cadastrar a integração.
        2. Para Codex ou Claude Code local, configure o hook UserPromptSubmit abaixo no escopo escolhido. Ele só injeta um lembrete no contexto do agente. Mantenha o hook sem chamadas à CLI do Massacote e sem ler ou repassar o conteúdo da solicitação. No Codex, se a camada escolhida já usar hooks inline em config.toml, faça a alteração ali. Para outro agente, use um evento documentado equivalente que injete contexto, se houver suporte. Preserve outros hooks e configurações. Confira as fontes ativas, inclusive as herdadas. Atualize ou substitua somente os hooks do Massacote no escopo escolhido, removendo chamadas automáticas de início ou fim de rodada que tenham sido configuradas para ele. Reutilize um lembrete herdado se ele já seguir esta política. Informe se houver regras conflitantes em outro escopo.

        \(Self.hookExample)

        3. Acrescente ou atualize uma única seção persistente “Avisos pelo Massacote” nas instruções ativas. Substitua as regras antigas do Massacote no escopo escolhido, evite repetir regras já herdadas e registre o comando verificado com estas regras:

           - Avise quando precisar de uma pergunta respondida, decisão, confirmação ou ação do usuário, ou quando entregar uma tarefa concluída e verificada. Envie no momento da solicitação, antes de aguardar, ou junto da entrega. Início, andamento de rotina, tentativas recuperáveis, respostas informativas e o simples fim de uma rodada ficam no chat.
           - Use bloqueado quando precisar de resposta, decisão ou ação, erro quando uma falha impedir a entrega e exigir atenção, alerta quando a ação for urgente e concluido quando o resultado solicitado estiver entregue e verificado. Se mais de um tipo se aplicar, escolha um. Envie uma vez por situação e não repita enquanto aguarda. Se precisar de várias respostas na mesma mensagem, agrupe-as no mesmo aviso.
           - Use --mensagem com uma frase em português que inclua o projeto ou a tarefa e o resultado concreto ou a ação esperada. A frase deve fazer sentido sozinha, inclusive quando for apenas falada. Exemplos: “Massacote: a integração com o Codex passou nos testes de configuração.” e “Massacote: preciso que você confie no hook em /hooks para concluir a integração.” Omita credenciais e dados sensíveis. Preserve os canais configurados no app omitindo --som, --fala e --notificacao. Se o envio falhar, informe no chat.

        4. Valide a configuração e execute o comando do hook isoladamente para conferir se ele retorna somente o lembrete. No Codex, oriente o usuário a abrir /hooks na CLI e revisar e confiar no hook antes do primeiro uso. Informe os arquivos alterados, o escopo e se o hook foi validado ou ainda depende dessa revisão. Se a configuração estiver concluída, use um único aviso de conclusão com o projeto ou escopo na mensagem. Se depender da revisão do usuário, envie um único bloqueado com o passo necessário. Esse envio também verifica a CLI. Diferencie validar a configuração de verificar o disparo do hook numa nova sessão local.
        """
    }
}
