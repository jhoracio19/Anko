import SwiftUI

/// Pantalla 6: bottom sheet de repaso libre.
struct FreeReviewSheet: View {
    let total: Int
    var onStart: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Repaso libre")
                    .font(AnkoFont.titleLarge)
                    .foregroundStyle(AnkoColor.onSurface)
                Text("Elige cuántas tarjetas practicar")
                    .font(AnkoFont.bodyMedium)
                    .foregroundStyle(AnkoColor.onSurfaceVariant)
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 16)

            VStack(spacing: 4) {
                option("5 al azar", n: 5, icon: "shuffle")
                option("10 al azar", n: 10, icon: "shuffle", recommended: true)
                option("20 al azar", n: 20, icon: "shuffle")
                option("Todas (\(total))", n: total, icon: "rectangle.stack")
            }
            .padding(.horizontal, 12)

            Label("El repaso libre no afecta tu programación", systemImage: "info.circle")
                .font(AnkoFont.bodyMedium)
                .foregroundStyle(AnkoColor.onSurfaceVariant)
                .padding(.horizontal, 24)
                .padding(.top, 16)

            Spacer(minLength: 12)

            Button("Cancelar") { dismiss() }
                .buttonStyle(OutlinedButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
        }
        .presentationDetents([.height(500)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AnkoRadius.xl)
        .presentationBackground(AnkoColor.surface2)
    }

    private func option(_ title: String, n: Int, icon: String, recommended: Bool = false) -> some View {
        let enabled = total > 0 && (n <= total || n == total)
        return Button { onStart(min(n, total)) } label: {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundStyle(AnkoColor.onSurfaceVariant)
                    .frame(width: 24)
                Text(title)
                    .font(AnkoFont.bodyLarge)
                    .foregroundStyle(AnkoColor.onSurface)
                Spacer()
                if recommended {
                    Text("Recomendado")
                        .font(AnkoFont.labelMedium)
                        .padding(.horizontal, 10).frame(height: 24)
                        .foregroundStyle(AnkoColor.onPrimaryContainer)
                        .background(AnkoColor.primaryContainer, in: Capsule())
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(recommended ? AnkoColor.surface3 : .clear, in: RoundedRectangle(cornerRadius: AnkoRadius.small))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}
