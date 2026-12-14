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
            No Codex, use AGENTS.md em CODEX_HOME (o padrão é ~/.codex) ou o AGENTS.override.md que já estiver ativo. No Claude Code, use o CLAUDE.md pessoal (por padrão, ~/.claude/CLAUDE.md). Para outro agente, identifique o arquivo de instruções pessoais reconhecido por ele. Limite as alterações a esse escopo e preserve os arquivos dos projetos.
            """
        case .project:
            """
            Configure o Massacote nas instruções do projeto aberto nesta sessão. Identifique a raiz do projeto antes de editar.
            No Codex, use o AGENTS.md da raiz ou o AGENTS.override.md que já estiver ativo ali. No Claude Code, use o CLAUDE.md do projeto, na raiz ou em .claude, seguindo a estrutura que o projeto já usa. Verifique antes se as instruções existentes já incluem o Massacote, inclusive por importação. Para outro agente, identifique o arquivo de instruções de projeto reconhecido por ele. Limite as alterações a esse projeto e preserve minhas instruções globais.
            """
        }
    }

    var prompt: String {
        """
        \(setupInstructions)

        1. Use sua ferramenta de terminal para localizar o Massacote e execute a ajuda antes de editar as instruções. Tente ~/.local/bin/massacote --help ou massacote --help se o comando estiver no PATH. Se for preciso, procure o executável em Massacote.app/Contents/MacOS/Massacote dentro de ~/Applications ou /Applications e rode o mesmo --help. Siga as convenções da sessão, como rtk proxy quando exigido. Se a CLI estiver indisponível, informe o que falta antes de cadastrar a integração.
        2. Leia a saída da ajuda para conhecer os eventos e as opções da versão instalada. Leia o arquivo de instruções ativo e acrescente ou atualize uma única seção “Avisos pelo Massacote”, preservando as outras regras. Se a regra já chegar por outro arquivo ativo no mesmo escopo, evite duplicá-la.
        3. Na seção persistente, registre o comando que funcionou, usando ~ ou $HOME para representar caminhos pessoais, e instrua o agente a executá-lo ao enviar avisos. Se instruções globais e locais pedirem o mesmo aviso, envie-o uma única vez. Use concluido após concluir e verificar a tarefa, bloqueado quando precisar de uma decisão ou ação do usuário, erro quando uma falha impedir a execução, atencao para um risco que permita continuar, alerta para algo urgente e aviso para uma atualização relevante. Envie uma frase curta em português com --mensagem, identificando o projeto ou a tarefa e dizendo o que aconteceu ou que ação é necessária. Quando útil, use --titulo para identificar o trabalho no banner. Preserve os canais configurados no Massacote omitindo --som, --fala e --notificacao.
        4. Envie um único aviso de teste pelo comando confirmado, com o evento aviso e a mensagem “Massacote configurado. Este é um aviso de teste.” Informe o arquivo efetivamente alterado, o escopo e o resultado retornado pela CLI. Explique que uma nova sessão permite conferir se o agente carregou as instruções.
        """
    }
}
