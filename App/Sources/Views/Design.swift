import FlexoKit
import SwiftUI
import UIKit

// Tokens de diseño de Flexo. Todo color, espacio y radio de la app sale de aquí.

enum Theme {
    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        func rgb(_ hex: UInt32) -> UIColor {
            UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) })
    }

    /// Eucalipto: un verde salvia sereno. Claro 5,4:1 sobre blanco; oscuro 7,5:1 sobre #1C1C1E.
    static let accent = dynamic(0x3A7564, 0x7FB8A4)
    /// Texto sobre el acento: blanco en claro, casi negro en oscuro (el acento oscuro es claro).
    static let onAccent = dynamic(0xFFFFFF, 0x0B1F19)
    /// Fondo tenue de lo seleccionado y de los avisos.
    static let accentSoft = dynamic(0xE6F0ED, 0x1E332C)
    /// Pista vacía de anillos y barras de progreso.
    static let accentTrack = dynamic(0xD5E3DF, 0x2A3F38)
    /// Texto secundario: al menos 4,5:1 sobre el lienzo y las tarjetas (el del sistema se queda corto en claro).
    static let secondaryText = dynamic(0x5F6068, 0xAEAEB2)
    /// Solo iconos y bordes, nunca texto.
    static let tertiary = dynamic(0x85858B, 0x8E8E93)

    /// Fondo de pantalla y de tarjeta (agrupado, como Salud y Fitness).
    static let canvas = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let fill = dynamic(0xE4E4EA, 0x2C2C2E)
}

/// Escala de espaciado: 4 / 8 / 12 / 16 / 24 / 32.
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

/// Radios, siempre con esquinas continuas.
enum Radius {
    static let thumb: CGFloat = 8
    static let tile: CGFloat = 14
    static let card: CGFloat = 20
    static let hero: CGFloat = 28
}

/// Tamaño mínimo de cualquier objetivo táctil.
let minTapTarget: CGFloat = 44

extension Shape where Self == RoundedRectangle {
    static func continuous(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}

extension View {
    /// Tarjeta silenciosa: fondo secundario, sin sombra ni borde.
    func card(padding: CGFloat = Space.l) -> some View {
        self.padding(padding)
            .background(Theme.card, in: .continuous(Radius.card))
    }

    /// Animación que se desactiva con Reducir movimiento.
    func motion<V: Equatable>(_ animation: Animation, value: V, reduce: Bool) -> some View {
        self.animation(reduce ? nil : animation, value: value)
    }
}

/// Foto de un estiramiento a sangre, recortada con esquinas continuas. El tamaño lo pone quien la usa.
struct StretchPhoto: View {
    let stretch: Stretch
    var index = 0
    var radius: CGFloat = Radius.thumb

    var body: some View {
        Theme.fill
            .overlay { StretchImage(stretch: stretch, index: index) }
            .clipShape(.continuous(radius))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Filas dentro de una tarjeta, separadas por líneas que empiezan donde empieza el texto.
struct CardRows<Item: Identifiable, Row: View>: View {
    let items: [Item]
    var dividerInset: CGFloat = Space.l
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(items) { item in
                row(item)
                if item.id != items.last?.id { Divider().padding(.leading, dividerInset) }
            }
        }
        .background(Theme.card, in: .continuous(Radius.card))
        .clipShape(.continuous(Radius.card))
    }
}

/// Fila con miniatura, título, detalle y flecha, para usar como etiqueta de un NavigationLink.
struct PhotoRow: View {
    static let dividerInset: CGFloat = Space.l + 72 + Space.m

    let stretch: Stretch?
    var index = 0
    let title: String
    let detail: String
    var bold = false
    var photoHeight: CGFloat = 48

    var body: some View {
        HStack(spacing: Space.m) {
            if let stretch { StretchPhoto(stretch: stretch, index: index).frame(width: 72, height: photoHeight) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(bold ? .headline : .body).foregroundStyle(.primary)
                Text(detail).font(.footnote).foregroundStyle(Theme.secondaryText)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.s)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Resalta la fila mientras se pulsa, como en una lista del sistema.
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(configuration.isPressed ? Theme.fill : .clear)
    }
}

/// Botón principal: cápsula a todo lo ancho con el acento.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, Space.l)
            .background(Theme.accent, in: Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

/// Anillo de progreso fino, al estilo de los anillos de Actividad pero con un solo color.
struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 8
    var animation: Animation? = .smooth

    var body: some View {
        ZStack {
            Circle().stroke(Theme.accentTrack, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(animation, value: progress)
        }
        .accessibilityHidden(true)
    }
}

/// Encabezado de sección de las pantallas con ScrollView.
struct SectionTitle: View {
    let title: String
    let prominent: Bool

    init(_ title: String, prominent: Bool = false) {
        self.title = title
        self.prominent = prominent
    }

    var body: some View {
        Text(title)
            .font(prominent ? .title2.weight(.bold) : .title3.weight(.semibold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Métrica: número grande redondeado y una etiqueta discreta debajo.
struct Metric: View {
    let value: Int
    let unit: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                Text("\(value)")
                    .font(.system(.title, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(value)))
                Text(unit).font(.subheadline.weight(.medium)).foregroundStyle(Theme.secondaryText)
            }
            Text(label).font(.footnote).foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value) \(unit)")
    }
}

/// Los últimos siete días: título, minutos y un círculo por día.
struct WeekCard: View {
    let stats: ProgressStats
    /// Sin título se muestra la racha.
    var title: String?

    private var heading: String {
        if let title { return title }
        let streak = stats.currentStreak()
        if streak == 0 { return "Empieza tu racha" }
        return streak == 1 ? "1 día de racha" : "\(streak) días de racha"
    }

    var body: some View {
        let minutes = stats.minutes(inLast: 7)
        VStack(spacing: Space.m) {
            HStack(spacing: Space.s) {
                Image(systemName: "flame").foregroundStyle(Theme.accent).accessibilityHidden(true)
                Text(heading).font(.headline)
                Spacer(minLength: Space.s)
                Text(title == nil ? "\(minutes) min en 7 días" : "\(minutes) min")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 0) {
                ForEach(stats.activity(weeks: 1)) { DayMark(day: $0) }
            }
        }
        .card()
    }

    private struct DayMark: View {
        let day: DayActivity

        var body: some View {
            let isToday = Calendar.current.isDateInToday(day.day)
            let active = day.seconds > 0
            VStack(spacing: Space.xs) {
                Text(day.day.formatted(.dateTime.weekday(.narrow)))
                    .font(.caption.weight(isToday ? .bold : .medium))
                    .foregroundStyle(isToday ? Color.primary : Theme.secondaryText)
                ZStack {
                    if active {
                        Circle().fill(Theme.accent)
                        Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.onAccent)
                    } else {
                        Circle().strokeBorder(isToday ? Theme.accent : Theme.tertiary, lineWidth: isToday ? 2 : 1.5)
                    }
                }
                .frame(width: 24, height: 24)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(day.day.formatted(.dateTime.weekday(.wide)))
            .accessibilityValue(active ? "Estiraste \(max(1, day.seconds / 60)) min" : "Sin sesión")
        }
    }
}

func dayUnit(_ count: Int) -> String { count == 1 ? "día" : "días" }
