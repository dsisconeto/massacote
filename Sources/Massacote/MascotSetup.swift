import SwiftUI

struct MascotSetup: View {
    let model: MassacoteModel
    let onConfirm: (Mascot) -> Void
    @State private var selected: Mascot?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)
    private var mascots: [Mascot] {
        Array(Mascot.allCases.dropFirst(3)) + [.dog, .cat, .gopher]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Label("Escolha seu mascote", systemImage: "pawprint.fill")
                    .font(.system(.title, design: .rounded, weight: .bold))
                Text("O mascote aparece e lê os avisos com sua própria voz do macOS.")
                    .foregroundStyle(.secondary)
            }
            ScrollView {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(mascots) { mascot in
                        mascotButton(mascot)
                    }
                }
                .padding(2)
            }
            HStack(spacing: 12) {
                if let selected {
                    Text("\(selected.title) · \(selected.systemVoice?.name ?? "Nenhuma voz disponível")")
                        .foregroundStyle(.secondary)
                    Button("Testar voz") { model.previewVoice(for: selected) }
                } else {
                    Text("Selecione um mascote para continuar.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Continuar") {
                    if let selected { onConfirm(selected) }
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(selected == nil)
            }
        }
        .tint(.massacoteAccent)
        .padding(22)
        .frame(minWidth: 670, minHeight: 490)
    }

    private func mascotButton(_ mascot: Mascot) -> some View {
        Button {
            selected = mascot
        } label: {
            VStack(spacing: 4) {
                Group {
                    if let artwork = IllustratedMascot.artwork(for: mascot) {
                        artwork.view(openness: 0)
                    } else {
                        Image(systemName: mascot.symbol)
                            .font(.system(size: 38))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 84, height: 84)
                .accessibilityHidden(true)
                Text(mascot.title)
                    .font(.callout.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                if selected == mascot {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.massacoteAccent, lineWidth: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == mascot ? [.isSelected] : [])
    }
}
