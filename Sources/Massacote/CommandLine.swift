import AppKit
import Darwin
import Foundation

enum LocalQueue {
    static let appDataDirectory = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Application Support/Massacote", directoryHint: .isDirectory)
    private static let directory = appDataDirectory.appending(path: "Inbox", directoryHint: .isDirectory)
    private static let temporaryInbox: URL? = {
        // Resolve the same per-user directory in the CLI and the app, even if TMPDIR differs.
        let length = confstr(_CS_DARWIN_USER_TEMP_DIR, nil, 0)
        guard length > 0 else { return nil }
        var path = [CChar](repeating: 0, count: length)
        let written = confstr(_CS_DARWIN_USER_TEMP_DIR, &path, path.count)
        guard written > 1, written <= path.count else { return nil }
        let directory = FileManager.default.string(withFileSystemRepresentation: path, length: written - 1)
        return URL(filePath: directory, directoryHint: .isDirectory)
            .appending(path: "tech.sisconeto.massacote.Inbox", directoryHint: .isDirectory)
    }()

    static func enqueue(_ delivery: Delivery) throws -> URL {
        let data = try JSONEncoder().encode(delivery)
        let filename = "\(Date.now.timeIntervalSince1970)-\(delivery.id.uuidString).json"
        do {
            return try write(data, named: filename, to: directory)
        } catch let error as NSError {
            guard let temporaryInbox, isPermissionDenied(error) else { throw error }
            do {
                return try write(data, named: filename, to: temporaryInbox)
            } catch let temporaryError {
                throw QueueWriteError(inbox: error, temporaryInbox: temporaryError)
            }
        }
    }

    private static func isPermissionDenied(_ error: NSError) -> Bool {
        switch error.domain {
        case NSCocoaErrorDomain:
            return error.code == CocoaError.fileWriteNoPermission.rawValue
        case NSPOSIXErrorDomain:
            return error.code == Int(EACCES) || error.code == Int(EPERM)
        default:
            return false
        }
    }

    private struct QueueWriteError: LocalizedError {
        let inbox: Error
        let temporaryInbox: Error

        var errorDescription: String? {
            "Fila local: \(inbox.localizedDescription) Fila temporária: \(temporaryInbox.localizedDescription)"
        }
    }

    private static func write(_ data: Data, named filename: String, to directory: URL) throws -> URL {
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]
        )
        let file = directory.appending(path: filename)
        try data.write(to: file, options: .atomic)
        return file
    }

    static func drain(recording record: (Delivery) throws -> Void) -> [Delivery] {
        let files = [directory, temporaryInbox].compactMap { $0 }.flatMap { inbox in
            (try? FileManager.default.contentsOfDirectory(
                at: inbox, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
            )) ?? []
        }
        let decoder = JSONDecoder()
        return files.filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { file in
                guard let data = try? Data(contentsOf: file) else { return nil }
                guard let delivery = try? decoder.decode(Delivery.self, from: data) else {
                    try? FileManager.default.removeItem(at: file)
                    return nil
                }
                do {
                    // Keep the event pending if saving it to history fails.
                    try record(delivery)
                    try FileManager.default.removeItem(at: file)
                    return delivery
                } catch {
                    return nil
                }
            }
    }
}

enum MassacoteCLI {
    static let bundleID = "tech.sisconeto.massacote"

    static var usage: String {
        let events = Event.allCases.map { event in
            "  \(event.rawValue.padding(toLength: 13, withPad: " ", startingAt: 0))\(event.detail)"
        }.joined(separator: "\n")

        return """
        Massacote — envie avisos do terminal para o Mac.

        Uso
          massacote EVENTO [opções]
          massacote --help

        Eventos
        \(events)

        Mensagem
          --mensagem TEXTO   Texto para a fala e a notificação. Use aspas se tiver espaços.
          --mensagem -       Lê o texto da entrada padrão, inclusive várias linhas.
          --titulo TEXTO     Altera o título da notificação.

        Canais
          --som              Toca o som configurado para o evento.
          --fala             Lê a mensagem em voz alta com a voz configurada.
          --notificacao      Envia uma notificação. Requer permissão no macOS.

        Sem opções de canal, o Massacote segue a configuração do evento no app.
        Ao indicar canais, o Massacote usa apenas os escolhidos para aquele envio.
        Você pode combinar canais sem alterar as preferências.

        Exemplos
          # Usa a configuração de Bloqueio do app.
          massacote bloqueado --mensagem "Preciso da sua confirmação para continuar."

          # Toca somente o som de Atenção.
          massacote atencao --som

          # Envia fala e notificação para este alerta.
          massacote alerta --fala --notificacao --titulo "Produção" --mensagem "Preciso de você agora."

          # Envia o texto recebido por um pipe.
          printf '%s\\n' 'A compilação falhou.' | massacote erro --mensagem -

        Enfileirado confirma que o evento foi gravado na fila local.
        Se estiver fechado, o Massacote abre em segundo plano para processar a fila.
        """
    }

    struct InvalidArgument: LocalizedError {
        let errorDescription: String?
        init(_ reason: String) { errorDescription = reason }
    }

    @MainActor
    static func run(_ arguments: [String]) -> Int32 {
        if arguments.isEmpty || arguments == ["--help"] || arguments == ["-h"] {
            print(usage)
            return 0
        }

        let delivery: Delivery
        do {
            delivery = try parse(arguments)
        } catch {
            report(error.localizedDescription + " Consulte massacote --help.")
            return 2
        }

        guard let bundle = appBundle() else {
            report("Abra ou instale o Massacote antes de usar a CLI.")
            return 1
        }

        let queuedFile: URL
        do {
            queuedFile = try LocalQueue.enqueue(delivery)
        } catch {
            report("Não foi possível gravar o evento: \(error.localizedDescription)")
            return 1
        }

        if NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty {
            let launch = Process()
            launch.executableURL = URL(filePath: "/usr/bin/open")
            launch.arguments = ["-g", "-a", bundle.path]
            launch.standardError = FileHandle.nullDevice
            do {
                try launch.run()
                launch.waitUntilExit()
                guard launch.terminationStatus == 0 else {
                    throw InvalidArgument("O macOS retornou o código \(launch.terminationStatus).")
                }
            } catch {
                // The sandbox can hide a running app from Launch Services.
                // The app removes the queue file once the event is saved in history.
                guard waitForReceipt(of: queuedFile) else {
                    report("Evento \(delivery.id) enfileirado. Abra o Massacote para entregá-lo.")
                    return 1
                }
            }
        }
        print("Enfileirado: \(delivery.id.uuidString)")
        return 0
    }

    private static func waitForReceipt(of file: URL) -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + .seconds(2)
        while FileManager.default.fileExists(atPath: file.path) {
            guard clock.now < deadline else { return false }
            Thread.sleep(forTimeInterval: 0.05)
        }
        return true
    }

    private static func parse(_ arguments: [String]) throws -> Delivery {
        guard let name = arguments.first, let event = Event(rawValue: name) else {
            throw InvalidArgument("Evento desconhecido.")
        }
        var remaining = arguments.dropFirst().makeIterator()
        var message: String?
        var title: String?
        var channels: Set<Channel> = []
        while let option = remaining.next() {
            switch option {
            case "--mensagem", "--titulo":
                guard let value = remaining.next(), !value.hasPrefix("--") else {
                    throw InvalidArgument("Informe um texto depois de \(option).")
                }
                if option == "--mensagem" {
                    message = value == "-" ? try readStdin() : value
                } else {
                    title = value
                }
            default:
                guard option.hasPrefix("--"), let channel = Channel(rawValue: String(option.dropFirst(2))) else {
                    throw InvalidArgument("Opção desconhecida: \(option).")
                }
                channels.insert(channel)
            }
        }
        return Delivery(id: UUID(), event: event, message: trimmed(message), title: trimmed(title),
                        channels: channels.isEmpty ? nil : channels)
    }

    private static func readStdin() throws -> String {
        guard let input = String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) else {
            throw InvalidArgument("A mensagem da entrada padrão precisa estar em UTF-8.")
        }
        return input
    }

    private static func trimmed(_ text: String?) -> String? {
        guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    private static func appBundle() -> URL? {
        if Bundle.main.bundleIdentifier == bundleID { return Bundle.main.bundleURL }
        let executable = URL(filePath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        let containingApp = executable.deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        if containingApp.pathExtension == "app", Bundle(url: containingApp)?.bundleIdentifier == bundleID {
            return containingApp
        }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }

    private static func report(_ text: String) {
        FileHandle.standardError.write(Data((text + "\n").utf8))
    }
}
