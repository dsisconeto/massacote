import AppKit
import SwiftUI

extension Color {
    static let massacoteAccent = Color(red: 1, green: 0.69, blue: 0.52)
}

private extension Color {
    static let canvas = Color(red: 0.103, green: 0.063, blue: 0.108)
    static let sidebar = Color(red: 0.133, green: 0.079, blue: 0.140)
    static let panel = Color(red: 0.174, green: 0.111, blue: 0.178)
    static let ink = Color(red: 0.985, green: 0.944, blue: 0.919)
    static let muted = Color(red: 0.745, green: 0.675, blue: 0.727)
    static let rule = Color.white.opacity(0.09)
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
}

struct Dashboard: View {
    private enum Page: Hashable {
        case event(Event)
        case voice
        case history
        case integration
    }

    @ObservedObject var model: MassacoteModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection: Page
    @State private var copiedText: String?
    @State private var tested = false

    init(model: MassacoteModel, startsAtIntegration: Bool) {
        self.model = model
        self.startsAtIntegration = startsAtIntegration
        _selection = State(initialValue: startsAtIntegration ? .integration : .event(.completed))
    }

    private let startsAtIntegration: Bool

    private var shouldRequestNotificationPermission: Bool {
        scenePhase == .active && (!startsAtIntegration || selection != .integration)
    }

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
        .tint(.massacoteAccent)
        .background(Color.canvas)
        .ignoresSafeArea()
        .onChange(of: selection) { _, _ in
            copiedText = nil
            tested = false
        }
        .onChange(of: shouldRequestNotificationPermission, initial: true) { _, shouldRequest in
            if shouldRequest { Task { await model.requestPermission() } }
        }
        .alert("Massacote", isPresented: Binding(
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
                    Text("Massacote").font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text("Seu mascote de avisos").font(.system(size: 12)).foregroundStyle(Color.muted)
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
                navButton("Mascote", icon: "pawprint.fill", color: .massacoteAccent, target: .voice)
                navButton("Histórico", icon: "clock.arrow.circlepath", color: .massacoteAccent, target: .history)
                navButton("Integração", icon: "terminal", color: .massacoteAccent, target: .integration)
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
                    channelRow("Fala", detail: "Leia em voz alta a mensagem do agente.", icon: "speaker.wave.2",
                               channel: .speech, event: event) {
                        Text(model.mascotVoiceName)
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
            if let mascot = model.preferences.mascot {
                Group {
                    if let artwork = IllustratedMascot.artwork(for: mascot) {
                        artwork.view(openness: 0)
                    } else {
                        Image(systemName: mascot.symbol)
                            .font(.system(size: 43, weight: .medium))
                            .foregroundStyle(Color.massacoteAccent)
                    }
                }
                .frame(width: 108, height: 108)
                .accessibilityHidden(true)
            }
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
        let command = "massacote \(event.rawValue) --mensagem \"…\""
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

    private var voicePage: some View {
        VStack(alignment: .leading, spacing: 22) {
            pageHeader("Seu mascote", icon: "pawprint.fill",
                       detail: "Escolha quem vai ler os avisos no seu Mac.")
            integrationCard("Personagem e voz") {
                Picker("Mascote", selection: $model.preferences.mascot) {
                    ForEach(Mascot.allCases) { mascot in
                        Text(mascot.title).tag(Optional(mascot))
                    }
                }
                .labelsHidden()
                .frame(width: 234)
                if let mascot = model.preferences.mascot, let artwork = IllustratedMascot.artwork(for: mascot) {
                    artwork.view(openness: 0)
                        .frame(width: 100, height: 100)
                        .accessibilityHidden(true)
                }
                LabeledContent("Voz do macOS", value: model.mascotVoiceName)
                Text("O personagem aparece sobre os outros apps enquanto lê o aviso.")
                    .font(.caption)
                    .foregroundStyle(Color.muted)
                Button("Testar mascote") { model.previewVoice() }
                    .disabled(model.preferences.mascot == nil)
            }
        }
    }

    private var historyPage: some View {
        VStack(alignment: .leading, spacing: 24) {
            pageHeader("Histórico", icon: "clock.arrow.circlepath",
                       detail: "Eventos recebidos pelo Massacote, do mais recente ao mais antigo.")
            if model.history.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Nenhum evento recebido").font(.system(size: 16, weight: .semibold))
                    Text("Envie um aviso pelo terminal para começar.")
                        .font(.system(size: 13)).foregroundStyle(Color.muted)
                    Text("massacote aviso --mensagem \"Olá, Massacote!\"")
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
                .foregroundStyle(Color.massacoteAccent)
                .accessibilityHidden(true)
            Text(title).font(.system(size: 33, weight: .bold, design: .rounded))
                .accessibilityAddTraits(.isHeader)
            Text(detail).font(.system(size: 13)).foregroundStyle(Color.muted)
        }
    }

    private var integrationPage: some View {
        VStack(alignment: .leading, spacing: 22) {
            pageHeader("Integração com agentes", icon: "terminal",
                       detail: "Copie um prompt para receber avisos quando o agente precisar de você ou concluir uma tarefa.")
            ForEach(IntegrationScope.allCases, id: \.self) { scope in
                integrationPromptCard(scope)
            }
            integrationCard("Canais por comando") {
                Text("Combine --som, --fala e --notificacao para escolher os canais de um evento.")
                    .font(.system(size: 12)).foregroundStyle(Color.muted)
                Text("massacote alerta --fala --mensagem \"Preciso de você.\"")
                    .font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
            }
        }
    }

    private func integrationPromptCard(_ scope: IntegrationScope) -> some View {
        let prompt = scope.prompt
        let key = "integration-\(scope)"
        let isCopied = copiedText == key

        return integrationCard(scope.title) {
            Text(scope.summary)
                .font(.system(size: 13)).foregroundStyle(Color.muted)
            Button {
                copy(prompt, key: key)
            } label: {
                Label(isCopied ? "Prompt copiado" : "Copiar prompt",
                      systemImage: isCopied ? "checkmark" : "document.on.document")
            }
            .buttonStyle(ActionButton(color: .massacoteAccent))
            .accessibilityLabel(isCopied ? "Prompt copiado — \(scope.title)" : "Copiar prompt — \(scope.title)")
            DisclosureGroup("Ver prompt") {
                Text(prompt)
                    .font(.system(size: 13)).lineSpacing(5)
                    .textSelection(.enabled)
                    .padding(.top, 8)
            }
            .accessibilityLabel("Ver prompt — \(scope.title)")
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
