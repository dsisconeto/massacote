import AppKit
import SwiftUI

private extension Color {
    static let canvas = Color(red: 0.063, green: 0.071, blue: 0.092)
    static let sidebar = Color(red: 0.080, green: 0.091, blue: 0.118)
    static let panel = Color(red: 0.105, green: 0.119, blue: 0.150)
    static let ink = Color(red: 0.940, green: 0.951, blue: 0.973)
    static let muted = Color(red: 0.630, green: 0.672, blue: 0.738)
    static let rule = Color.white.opacity(0.09)
    static let accent = Color(red: 0.770, green: 0.704, blue: 1)
}

private extension Event {
    var icon: String {
        switch self {
        case .completed: "checkmark"
        case .error: "xmark"
        case .blocked: "pause"
        case .warning: "exclamationmark.triangle"
        case .alert: "bolt.fill"
        case .notice: "text.bubble"
        }
    }

    var color: Color {
        switch self {
        case .completed: Color(red: 0.60, green: 0.90, blue: 0.75)
        case .error: Color(red: 1.00, green: 0.54, blue: 0.57)
        case .blocked: Color(red: 0.99, green: 0.72, blue: 0.46)
        case .warning: Color(red: 0.99, green: 0.85, blue: 0.53)
        case .alert: Color(red: 1.00, green: 0.58, blue: 0.76)
        case .notice: Color(red: 0.68, green: 0.77, blue: 1.00)
        }
    }

    var waveform: [CGFloat] {
        switch self {
        case .completed: [5, 8, 14, 27, 36, 21, 11, 16, 26, 42, 54, 30, 16, 8, 5]
        case .error: [6, 13, 36, 55, 34, 14, 7, 27, 40, 24, 12, 7, 6, 4, 3]
        case .blocked: [6, 17, 37, 49, 30, 12, 6, 11, 35, 49, 30, 16, 9, 6, 4]
        case .warning: [5, 16, 31, 42, 22, 7, 13, 20, 39, 50, 38, 16, 10, 5, 4]
        case .alert: [17, 34, 53, 27, 7, 22, 42, 60, 37, 7, 25, 45, 53, 28, 12]
        case .notice: [4, 13, 31, 46, 37, 19, 11, 18, 28, 35, 27, 16, 10, 6, 4]
        }
    }
}

struct Dashboard: View {
    private enum Page: Hashable {
        case event(Event)
        case voice
        case history
        case integration
    }

    @ObservedObject var model: PulsoModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection: Page = .event(.completed)
    @State private var copiedText: String?
    @State private var tested = false

    private let agentInstructions = """
    Use ~/.local/bin/pulso para me avisar durante a tarefa. Envie uma frase curta em português com --mensagem. Use concluido ao terminar, erro quando uma falha impedir a execução, bloqueado quando precisar de mim, atencao para um risco que permita continuar, alerta para algo urgente e aviso para uma atualização. Respeite os canais configurados no app.
    """

    var body: some View {
        HStack(spacing: 0) {
            navigation
            Rectangle().fill(Color.rule).frame(width: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    switch selection {
                    case .event(let event):
                        eventPage(event)
                    case .voice:
                        voicePage
                    case .history:
                        historyPage
                    case .integration:
                        integrationPage
                    }
                }
                .frame(maxWidth: 780)
                .padding(.horizontal, 36)
                .padding(.top, 36)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.top)
            .id(selection)
            .background(Color.canvas)
        }
        .frame(minWidth: 860, minHeight: 626)
        .foregroundStyle(Color.ink)
        .background(Color.canvas)
        .ignoresSafeArea()
        .onChange(of: selection) { _, _ in
            copiedText = nil
            tested = false
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { Task { await model.requestPermission() } }
        }
        .alert("Pulso", isPresented: Binding(
            get: { model.playbackError != nil }, set: { if !$0 { model.dismissError() } }
        )) {
            Button("OK") { model.dismissError() }
        } message: {
            Text(model.playbackError ?? "")
        }
    }

    private var navigation: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 49, height: 49)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pulso").font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text("Alertas no Mac").font(.system(size: 12)).foregroundStyle(Color.muted)
                }
            }
            .padding(.bottom, 34)
            Text("Eventos")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.muted)
                .padding(.leading, 10)
                .padding(.bottom, 9)
            VStack(spacing: 4) {
                ForEach(Event.allCases) { event in
                    navButton(event.title, icon: event.icon, color: event.color, target: .event(event))
                }
            }
            Rectangle().fill(Color.rule).frame(height: 1).padding(.vertical, 20)
            VStack(spacing: 4) {
                navButton("Voz", icon: "speaker.wave.2", color: .accent, target: .voice)
                navButton("Histórico", icon: "clock.arrow.circlepath", color: .accent, target: .history)
                navButton("Integração", icon: "terminal", color: .accent, target: .integration)
            }
            Spacer(minLength: 22)
            Rectangle().fill(Color.rule).frame(height: 1).padding(.bottom, 15)
            HStack(alignment: .top, spacing: 9) {
                Circle()
                    .fill(Event.completed.color)
                    .frame(width: 6, height: 6)
                    .padding(.top, 5)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pronto para receber").font(.system(size: 12, weight: .medium))
                    if let delivery = model.lastDelivery {
                        Text("Último evento · \(delivery.event.title)")
                            .font(.system(size: 11)).foregroundStyle(Color.muted)
                    } else {
                        Text("Disponível na barra de menus").font(.system(size: 11)).foregroundStyle(Color.muted)
                    }
                }
            }
            .padding(.leading, 5)
        }
        .padding(.horizontal, 20)
        .padding(.top, 49)
        .padding(.bottom, 23)
        .frame(width: 232)
        .frame(maxHeight: .infinity)
        .background(Color.sidebar)
    }

    private func navButton(_ title: String, icon: String, color: Color, target: Page) -> some View {
        let selected = selection == target
        return Button {
            selection = target
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 25, height: 25)
                    .background(color.opacity(selected ? 0.16 : 0.08), in: RoundedRectangle(cornerRadius: 7))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 12, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Color.ink : Color.muted)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold)).foregroundStyle(color)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 9)
            .frame(height: 40)
            .background(selected ? color.opacity(0.075) : .clear, in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? color.opacity(0.16) : .clear)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func eventPage(_ event: Event) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            hero(event)
            VStack(alignment: .leading, spacing: 10) {
                Text("Como avisar").font(.system(size: 16, weight: .semibold))
                VStack(spacing: 0) {
                    channelRow("Som", detail: "Toque um sinal para este evento.", icon: "waveform",
                               channel: .sound, event: event) {
                        HStack(spacing: 12) {
                            Picker("Som do evento", selection: toneBinding(event)) {
                                ForEach(Tone.allCases) { tone in Text(tone.title).tag(tone) }
                            }
                            .labelsHidden()
                            .frame(width: 115)
                            Button {
                                model.playSample(model.preferences[event].tone)
                            } label: {
                                Image(systemName: "play.fill").frame(width: 22, height: 19)
                            }
                            .help("Ouvir o som selecionado")
                            .accessibilityLabel("Ouvir o som selecionado")
                            Slider(value: $model.preferences.soundVolume, in: 0...1)
                                .tint(event.color)
                                .frame(width: 94)
                                .accessibilityLabel("Volume dos sons")
                            Text(model.preferences.soundVolume, format: .percent.precision(.fractionLength(0)))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(Color.muted)
                                .frame(width: 35, alignment: .trailing)
                        }
                    }
                    divider
                    channelRow("Fala", detail: "Leia em voz alta a mensagem do Codex.", icon: "speaker.wave.2",
                               channel: .speech, event: event) {
                        voicePicker
                    }
                    divider
                    channelRow("Notificação", detail: "Mostre a mensagem no macOS.", icon: "bell",
                               channel: .notification, event: event) {
                        notificationControl
                    }
                }
                .background(Color.panel, in: RoundedRectangle(cornerRadius: 16))
                .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.rule).allowsHitTesting(false) }
            }
            eventFooter(event)
        }
    }

    private func hero(_ event: Event) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 9) {
                Image(systemName: event.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(event.color)
                    .frame(width: 41, height: 41)
                    .background(event.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                Text(event.title).font(.system(size: 33, weight: .bold, design: .rounded))
                    .accessibilityAddTraits(.isHeader)
                Text(event.detail).font(.system(size: 13)).foregroundStyle(Color.muted)
            }
            Spacer(minLength: 6)
            HStack(spacing: 5) {
                ForEach(Array(event.waveform.enumerated()), id: \.offset) { _, height in
                    Capsule()
                        .fill(event.color.opacity(0.25 + Double(height) / 115))
                        .frame(width: 4, height: height)
                }
            }
            .padding(.trailing, 8)
            .accessibilityHidden(true)
        }
        .padding(23)
        .background {
            RoundedRectangle(cornerRadius: 19)
                .fill(.linearGradient(colors: [event.color.opacity(0.14), Color.panel],
                                      startPoint: .trailing, endPoint: .leading))
        }
        .overlay { RoundedRectangle(cornerRadius: 19).strokeBorder(event.color.opacity(0.16)).allowsHitTesting(false) }
    }

    private var divider: some View {
        Rectangle().fill(Color.rule).frame(height: 1).padding(.horizontal, 17)
    }

    private func channelRow<Controls: View>(
        _ title: String, detail: String, icon: String, channel: Channel, event: Event,
        @ViewBuilder controls: () -> Controls
    ) -> some View {
        let enabled = channelBinding(channel, event: event)
        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 11) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(event.color)
                    .frame(width: 34, height: 34)
                    .background(event.color.opacity(0.085), in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(detail).font(.system(size: 11)).foregroundStyle(Color.muted)
                }
                Spacer()
                Toggle(title, isOn: enabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(event.color.opacity(0.82))
            }
            if enabled.wrappedValue {
                controls().padding(.leading, 45)
            }
        }
        .padding(.horizontal, 17)
        .padding(.vertical, 12)
    }

    @ViewBuilder private var notificationControl: some View {
        switch model.permission {
        case .ready:
            Label("Permitida pelo macOS", systemImage: "checkmark.circle")
                .font(.system(size: 11))
                .foregroundStyle(Event.completed.color)
        case .unrequested, .denied:
            HStack(spacing: 9) {
                Text("Permissão do macOS necessária")
                    .font(.system(size: 11)).foregroundStyle(Color.muted)
                if model.permission == .denied {
                    Button("Abrir Ajustes") { model.openNotificationSettings() }
                } else {
                    Button("Ativar") { Task { await model.requestPermission() } }
                }
            }
        case .unknown:
            Text("Verificando permissão…").font(.system(size: 11)).foregroundStyle(Color.muted)
        }
    }

    private func eventFooter(_ event: Event) -> some View {
        let command = "pulso \(event.rawValue) --mensagem \"…\""
        return HStack(spacing: 10) {
            Button {
                copy(command.replacingOccurrences(of: "…", with: event.sample), key: command)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: copiedText == command ? "checkmark" : "terminal")
                    Text(copiedText == command ? "Comando copiado" : command)
                        .lineLimit(1)
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color.muted)
                .padding(.horizontal, 11)
                .frame(height: 33)
                .background(Color.panel, in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .help("Copiar comando de exemplo")
            Spacer(minLength: 1)
            Button {
                model.test(event)
                tested = true
            } label: {
                Label(tested ? "Testar novamente" : "Testar evento", systemImage: "play.fill")
            }
            .buttonStyle(ActionButton(color: event.color))
            .disabled(model.preferences[event].channels.isEmpty)
            .help("Dispara os canais ativados com uma mensagem de exemplo")
        }
    }

    private var voicePicker: some View {
        Picker("Voz padrão", selection: $model.preferences.voiceIdentifier) {
            Text("Automática · Português (Brasil)").tag(nil as String?)
            ForEach(model.voices) { voice in Text(voice.label).tag(Optional(voice.id)) }
        }
        .labelsHidden()
        .frame(width: 234)
    }

    private var voicePage: some View {
        VStack(alignment: .leading, spacing: 22) {
            pageHeader("Voz", icon: "speaker.wave.2",
                       detail: "Escolha a voz que lê os avisos de todos os eventos.")
            integrationCard("Voz dos avisos") {
                voicePicker
                Button("Ouvir exemplo") { model.previewVoice() }
            }
        }
    }

    private var historyPage: some View {
        VStack(alignment: .leading, spacing: 24) {
            pageHeader("Histórico", icon: "clock.arrow.circlepath",
                       detail: "Eventos recebidos pelo Pulso, do mais recente ao mais antigo.")
            if model.history.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Nenhum evento recebido").font(.system(size: 16, weight: .semibold))
                    Text("Envie um aviso pelo terminal para começar.")
                        .font(.system(size: 13)).foregroundStyle(Color.muted)
                    Text("pulso aviso --mensagem \"Olá, Pulso!\"")
                        .font(.system(size: 12, design: .monospaced))
                        .textSelection(.enabled)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
                .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.rule).allowsHitTesting(false) }
            } else {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(model.history) { entry in
                        historyRow(entry, showsConnector: entry.id != model.history.last?.id)
                    }
                }
            }
        }
    }

    private func historyRow(_ entry: ReceivedEvent, showsConnector: Bool) -> some View {
        let delivery = entry.delivery
        let event = delivery.event
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text(event.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(event.color)
                Spacer(minLength: 8)
                Text(entry.receivedAt, format: .dateTime.day().month(.abbreviated).year().hour().minute())
                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.muted)
            }
            if let title = delivery.title {
                Text(title).font(.system(size: 15, weight: .semibold)).textSelection(.enabled)
            }
            if let message = delivery.message {
                Text(message)
                    .font(.system(size: 13))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            } else if delivery.title == nil {
                Text("Sem mensagem").font(.system(size: 12)).foregroundStyle(Color.muted)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.rule).allowsHitTesting(false) }
        .padding(.bottom, 12)
        .padding(.leading, 45)
        .overlay(alignment: .topLeading) {
            VStack(spacing: 0) {
                Image(systemName: event.icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(event.color)
                    .frame(width: 31, height: 31)
                    .background(event.color.opacity(0.11), in: RoundedRectangle(cornerRadius: 9))
                if showsConnector {
                    Rectangle().fill(Color.rule).frame(width: 1)
                }
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }
    }

    private func pageHeader(_ title: String, icon: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Color.accent)
                .accessibilityHidden(true)
            Text(title).font(.system(size: 33, weight: .bold, design: .rounded))
                .accessibilityAddTraits(.isHeader)
            Text(detail).font(.system(size: 13)).foregroundStyle(Color.muted)
        }
    }

    private var integrationPage: some View {
        VStack(alignment: .leading, spacing: 22) {
            pageHeader("Integração com Codex", icon: "terminal",
                       detail: "Use a CLI para enviar uma mensagem a partir de uma tarefa.")
            integrationCard("Instruções para o Codex") {
                Text("Cole este texto no chat ou no AGENTS.md do projeto.")
                    .font(.system(size: 12)).foregroundStyle(Color.muted)
                Text(agentInstructions)
                    .font(.system(size: 13)).lineSpacing(5).textSelection(.enabled)
                Button {
                    copy(agentInstructions, key: "instructions")
                } label: {
                    Label(copiedText == "instructions" ? "Instruções copiadas" : "Copiar instruções",
                          systemImage: copiedText == "instructions" ? "checkmark" : "document.on.document")
                }
                .buttonStyle(ActionButton(color: .accent))
            }
            integrationCard("Canais por comando") {
                Text("Combine --som, --fala e --notificacao para escolher os canais de um evento.")
                    .font(.system(size: 12)).foregroundStyle(Color.muted)
                Text("pulso alerta --fala --mensagem \"Preciso de você.\"")
                    .font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
            }
        }
    }

    private func integrationCard<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.system(size: 15, weight: .semibold))
            content()
        }
        .padding(19)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.rule).allowsHitTesting(false) }
    }

    private func channelBinding(_ channel: Channel, event: Event) -> Binding<Bool> {
        Binding {
            model.preferences[event].channels.contains(channel)
        } set: { enabled in
            if enabled {
                model.preferences[event].channels.insert(channel)
            } else {
                model.preferences[event].channels.remove(channel)
            }
        }
    }

    private func toneBinding(_ event: Event) -> Binding<Tone> {
        Binding { model.preferences[event].tone } set: { model.preferences[event].tone = $0 }
    }

    private func copy(_ text: String, key: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copiedText = key
    }
}

private struct ActionButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 14)
            .frame(height: 34)
            .foregroundStyle(Color.canvas)
            .background(color.opacity(configuration.isPressed ? 0.72 : 1), in: RoundedRectangle(cornerRadius: 8))
            .opacity(isEnabled ? 1 : 0.4)
    }
}
