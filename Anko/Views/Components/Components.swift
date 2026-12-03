import SwiftUI

/// Logo de Anko: pila de tarjetas sobre contenedor azul.
struct AnkoLogo: View {
    var size: CGFloat = 72
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(AnkoColor.primaryContainer)
            RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
                .fill(AnkoColor.primary.opacity(0.35))
                .frame(width: size * 0.42, height: size * 0.52)
                .rotationEffect(.degrees(-12))
                .offset(x: -size * 0.07)
            RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
                .fill(AnkoColor.primary)
                .frame(width: size * 0.42, height: size * 0.52)
                .rotationEffect(.degrees(8))
                .offset(x: size * 0.07)
            Text("A")
                .font(.system(size: size * 0.3, weight: .heavy, design: .rounded))
                .foregroundStyle(AnkoColor.onPrimary)
                .rotationEffect(.degrees(8))
                .offset(x: size * 0.07)
        }
        .frame(width: size, height: size)
    }
}

/// Anillo de progreso circular.
struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 8
    var size: CGFloat = 72
    var body: some View {
        ZStack {
            Circle().stroke(AnkoColor.surface4, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(AnkoColor.primary, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int((progress * 100).rounded()))%")
                .font(AnkoFont.titleMedium)
                .foregroundStyle(AnkoColor.onSurface)
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.4), value: progress)
    }
}

/// Barra de progreso lineal estilo Material 3.
struct LinearBar: View {
    var progress: Double
    var height: CGFloat = 4
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(AnkoColor.surface4)
                Capsule().fill(AnkoColor.primary)
                    .frame(width: g.size.width * max(0, min(1, progress)))
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.3), value: progress)
    }
}

/// Insignia de pendientes.
struct CountBadge: View {
    let count: Int
    var body: some View {
        Text("\(count)")
            .font(AnkoFont.labelMedium)
            .monospacedDigit()
            .padding(.horizontal, 10)
            .frame(minWidth: 28, minHeight: 24)
            .foregroundStyle(count > 0 ? AnkoColor.onPrimary : AnkoColor.onSurfaceVariant)
            .background(count > 0 ? AnkoColor.primary : AnkoColor.surface4, in: Capsule())
    }
}

/// Contenedor de ícono de mazo/carpeta.
struct IconTile: View {
    let systemName: String
    var size: CGFloat = 44
    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(AnkoColor.onPrimaryContainer)
            .frame(width: size, height: size)
            .background(AnkoColor.primaryContainer, in: RoundedRectangle(cornerRadius: size * 0.32, style: .continuous))
    }
}

/// Chip de filtro Material 3.
struct FilterChip: View {
    let title: String
    let selected: Bool
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if selected { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)) }
                Text(title).font(AnkoFont.labelLarge)
            }
            .padding(.horizontal, 14)
            .frame(height: 34)
            .foregroundStyle(selected ? AnkoColor.onPrimaryContainer : AnkoColor.onSurfaceVariant)
            .background(selected ? AnkoColor.primaryContainer : .clear, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .strokeBorder(selected ? .clear : AnkoColor.outline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// Barra superior pequeña estilo Material (atrás, título, acciones).
struct TopBar<Trailing: View>: View {
    var title: String
    var subtitle: String? = nil
    var onBack: (() -> Void)? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 4) {
            if let onBack { IconButton(systemName: "arrow.left", action: onBack) }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(AnkoFont.titleLarge).lineLimit(1)
                if let subtitle {
                    Text(subtitle).font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant).lineLimit(1)
                }
            }
            .foregroundStyle(AnkoColor.onSurface)
            .padding(.leading, onBack == nil ? 12 : 4)
            Spacer()
            trailing()
        }
        .padding(.horizontal, 4)
        .frame(height: 64)
    }
}

/// Fila de mazo (sección "Mazos recientes" y carpetas).
struct DeckRow: View {
    let deck: Deck
    let pending: Int
    var showPath = false
    var body: some View {
        HStack(spacing: 14) {
            IconTile(systemName: deck.icon)
            VStack(alignment: .leading, spacing: 3) {
                Text(showPath ? deck.shortPath : deck.title)
                    .font(AnkoFont.titleMedium)
                    .foregroundStyle(AnkoColor.onSurface)
                    .lineLimit(1)
                Text("\(deck.cards.count) tarjetas")
                    .font(AnkoFont.bodyMedium)
                    .foregroundStyle(AnkoColor.onSurfaceVariant)
            }
            Spacer(minLength: 8)
            CountBadge(count: pending)
        }
        .padding(14)
        .ankoCard(AnkoColor.surface2, radius: AnkoRadius.large)
        .contentShape(Rectangle())
    }
}

/// Fila de carpeta.
struct FolderRow: View {
    let name: String
    let deckCount: Int
    let pending: Int
    var body: some View {
        HStack(spacing: 14) {
            IconTile(systemName: "folder.fill")
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(AnkoFont.titleMedium).foregroundStyle(AnkoColor.onSurface).lineLimit(1)
                Text("\(deckCount) \(deckCount == 1 ? "mazo" : "mazos")")
                    .font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
            }
            Spacer(minLength: 8)
            if pending > 0 {
                Text("\(pending) pendientes")
                    .font(AnkoFont.labelMedium)
                    .foregroundStyle(AnkoColor.onPrimaryContainer)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AnkoColor.onSurfaceVariant)
        }
        .padding(14)
        .ankoCard(AnkoColor.surface1, radius: AnkoRadius.large)
        .contentShape(Rectangle())
    }
}

/// Campo de texto con contorno (Material outlined text field).
struct OutlinedField: View {
    let label: String
    @Binding var text: String
    var axis: Axis = .horizontal
    var monospaced = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(AnkoFont.labelMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
            TextField("", text: $text, axis: axis)
                .font(monospaced ? AnkoFont.code : AnkoFont.bodyLarge)
                .foregroundStyle(AnkoColor.onSurface)
                .lineLimit(axis == .vertical ? 2...6 : 1...1)
                .padding(14)
                .background(AnkoColor.surface1, in: RoundedRectangle(cornerRadius: AnkoRadius.small))
                .overlay(RoundedRectangle(cornerRadius: AnkoRadius.small).strokeBorder(AnkoColor.outline, lineWidth: 1))
        }
    }
}
