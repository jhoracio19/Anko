import SwiftUI

// MARK: - Tokens de color (Material 3, tema oscuro)

extension Color {
    /// Crea un color a partir de un entero hexadecimal 0xRRGGBB.
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

enum AnkoColor {
    // Fondo y superficies elevadas
    static let background = Color(hex: 0x090A0C)
    static let surface1 = Color(hex: 0x111316)
    static let surface2 = Color(hex: 0x17191D)
    static let surface3 = Color(hex: 0x1D2025)
    static let surface4 = Color(hex: 0x25282E)

    // Texto
    static let onSurface = Color(hex: 0xF4F5F7)
    static let onSurfaceVariant = Color(hex: 0x8D9098)

    // Bordes
    static let outline = Color(hex: 0x5F636C)
    static let outlineVariant = Color(hex: 0x292C32)

    // Primario
    static let primary = Color(hex: 0x78A9FF)
    static let onPrimary = Color(hex: 0x08101F)
    static let primaryContainer = Color(hex: 0x172238)
    static let onPrimaryContainer = Color(hex: 0xB8D2FF)

    // Botones de calificación (borde superior)
    static let again = Color(hex: 0x555961)
    static let hard = Color(hex: 0x777B84)
    static let good = Color(hex: 0x9FC1FF)
    static let easy = Color(hex: 0x78A9FF)
}

enum AnkoRadius {
    static let small: CGFloat = 14
    static let medium: CGFloat = 16
    static let large: CGFloat = 20
    static let xl: CGFloat = 28
}

// MARK: - Tipografía (sistema, equivalente a Roboto)

enum AnkoFont {
    static let displaySmall = Font.system(size: 34, weight: .bold)
    static let headlineSmall = Font.system(size: 24, weight: .semibold)
    static let titleLarge = Font.system(size: 22, weight: .semibold)
    static let titleMedium = Font.system(size: 16, weight: .semibold)
    static let bodyLarge = Font.system(size: 16)
    static let bodyMedium = Font.system(size: 14)
    static let labelLarge = Font.system(size: 14, weight: .semibold)
    static let labelMedium = Font.system(size: 12, weight: .semibold)
    static let labelSmall = Font.system(size: 11, weight: .semibold)
    static let code = Font.system(size: 14, design: .monospaced)
}

// MARK: - Modificadores reutilizables

struct CardSurface: ViewModifier {
    var color: Color = AnkoColor.surface2
    var radius: CGFloat = AnkoRadius.large
    func body(content: Content) -> some View {
        content
            .background(color, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(AnkoColor.outlineVariant, lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
    }
}

extension View {
    func ankoCard(_ color: Color = AnkoColor.surface2, radius: CGFloat = AnkoRadius.large) -> some View {
        modifier(CardSurface(color: color, radius: radius))
    }

    /// Etiqueta de sección estilo Material ("CARPETAS", "MAZOS RECIENTES").
    func sectionLabelStyle() -> some View {
        self.font(AnkoFont.labelMedium)
            .tracking(1.2)
            .foregroundStyle(AnkoColor.onSurfaceVariant)
    }
}

// MARK: - Botones

struct FilledButtonStyle: ButtonStyle {
    var fullWidth = true
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AnkoFont.labelLarge)
            .padding(.horizontal, 24)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 52)
            .foregroundStyle(isEnabled ? AnkoColor.onPrimary : AnkoColor.onSurfaceVariant)
            .background(isEnabled ? AnkoColor.primary : AnkoColor.surface4, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct TonalButtonStyle: ButtonStyle {
    var fullWidth = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AnkoFont.labelLarge)
            .padding(.horizontal, 24)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 52)
            .foregroundStyle(AnkoColor.onPrimaryContainer)
            .background(AnkoColor.primaryContainer, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct OutlinedButtonStyle: ButtonStyle {
    var fullWidth = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AnkoFont.labelLarge)
            .padding(.horizontal, 24)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 52)
            .foregroundStyle(AnkoColor.primary)
            .overlay(Capsule().strokeBorder(AnkoColor.outline, lineWidth: 1))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct IconButton: View {
    let systemName: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(AnkoColor.onSurface)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}
