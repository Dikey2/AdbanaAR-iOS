import CoreLocation
import SwiftUI

/// Plato que se abre desde Inicio (carrusel AR o resultados), con el restaurante al que pertenece.
struct PlatoInicio: Hashable {
    let slug: String
    let restauranteNombre: String
    let producto: ProductoDTO

    var tieneModelo: Bool { producto.modeloUSDZ != nil || producto.modelo3D != nil }
}

/// Filtros rápidos bajo el buscador. Solo usan datos reales de la carta (modelo 3D, precio y rubro).
enum FiltroRapido: String, CaseIterable, Identifiable {
    case conAR, economico, postres

    var id: String { rawValue }

    static let precioEconomico: Decimal = 20

    var titulo: String {
        switch self {
        case .conAR: return "Con 3D y AR"
        case .economico: return "Hasta S/ 20"
        case .postres: return "Postres"
        }
    }

    var icono: String {
        switch self {
        case .conAR: return "arkit"
        case .economico: return "tag"
        case .postres: return "birthday.cake"
        }
    }

    func acepta(_ p: ProductoDTO, de r: DemoRestaurante) -> Bool {
        switch self {
        case .conAR: return p.modeloUSDZ != nil || p.modelo3D != nil
        case .economico: return p.precio.value <= Self.precioEconomico
        case .postres: return r.rubro == .postres
        }
    }
}

// MARK: - Saludo

enum Saludo {
    static func texto(hora: Int = Calendar.current.component(.hour, from: .now), nombre: String?) -> String {
        let base: String
        switch hora {
        case 5..<12: base = "Buenos días"
        case 12..<19: base = "Buenas tardes"
        default: base = "Buenas noches"
        }
        guard let nombre, !nombre.isEmpty else { return base }
        return "\(base), \(nombre)"
    }

    /// Nombre a mostrar: la parte del correo antes de "@", "invitado" si la sesión es anónima, o nada sin sesión.
    @MainActor
    static func nombre(_ firebase: FirebaseService) -> String? {
        guard firebase.estado == .conectado else { return nil }
        if firebase.esAnonimo { return "invitado" }
        return firebase.email?.split(separator: "@").first.map(String.init)
    }
}

// MARK: - Filtros rápidos

struct FiltrosRapidos: View {
    @Binding var seleccion: FiltroRapido?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(FiltroRapido.allCases) { f in
                    let activo = seleccion == f
                    Button {
                        withAnimation(.snappy) { seleccion = activo ? nil : f }
                    } label: {
                        Label(f.titulo, systemImage: f.icono)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .foregroundStyle(activo ? Color.white : Color.primary)
                            .background(activo ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(activo ? .isSelected : [])
                    .accessibilityIdentifier("filtro-\(f.rawValue)")
                }
            }
            .padding(.horizontal)
        }
    }
}

// MARK: - Pedido en curso

struct TarjetaPedidoEnCurso: View {
    let registro: HistorialRegistro
    let accion: () -> Void

    var body: some View {
        let estado = registro.status
        let tipo = Modalidad(rawValue: registro.tipo)
        Button(action: accion) {
            HStack(spacing: 14) {
                Image(systemName: estado.icono)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Tu pedido en curso").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(estado.titulo(para: tipo)).font(.headline)
                    Text("\(registro.restauranteNombre) · Pedido #\(registro.pedidoId)")
                        .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 4) {
                    if let total = Decimal(string: registro.total) {
                        Text(Money.format(total)).font(.subheadline.bold())
                    }
                    Text("Seguir").font(.caption.bold()).foregroundStyle(Color.accentColor)
                }
            }
            .padding(14)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.accentColor.opacity(0.5), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Abre el seguimiento del pedido")
        .accessibilityIdentifier("pedidoEnCurso")
    }
}

// MARK: - Cómo funciona

struct GuiaComoFunciona: View {
    let cerrar: () -> Void

    private let pasos: [(icono: String, titulo: String, detalle: String)] = [
        ("qrcode.viewfinder", "Escanea", "El QR de tu mesa abre la carta del restaurante."),
        ("cube.transparent", "Míralo en 3D", "Ve el plato a tamaño real o ponlo sobre tu mesa con AR."),
        ("slider.horizontal.3", "Personaliza y pide", "Quita ingredientes, agrégalo al carrito y sigue tu pedido."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Cómo funciona").font(.subheadline.bold())
                Spacer()
                Button(action: cerrar) {
                    Image(systemName: "xmark").font(.caption.bold()).foregroundStyle(.secondary)
                        .padding(7)
                        .background(Color(.tertiarySystemFill), in: Circle())
                }
                .accessibilityLabel("Ocultar cómo funciona")
                .accessibilityIdentifier("cerrarGuia")
            }
            HStack(alignment: .top, spacing: 10) {
                ForEach(Array(pasos.enumerated()), id: \.offset) { i, paso in
                    // Paso compacto: icono y título; el detalle se lee con VoiceOver.
                    VStack(spacing: 6) {
                        Image(systemName: paso.icono)
                            .font(.headline)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 36, height: 36)
                            .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 11))
                        Text("\(i + 1). \(paso.titulo)")
                            .font(.caption.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Paso \(i + 1): \(paso.titulo). \(paso.detalle)")
                }
            }
        }
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
        .accessibilityIdentifier("guiaComoFunciona")
    }
}

// MARK: - Pruébalo en AR

struct CarruselPlatosAR: View {
    let platos: [PlatoInicio]
    let api: APIClient
    let abrir: (PlatoInicio) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Pruébalo en AR").font(.title3.bold())
                Text("Platos escaneados en 3D: ponlos sobre tu mesa antes de pedir")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(platos, id: \.self) { plato in
                        Button { abrir(plato) } label: { tarjeta(plato) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("platoAR-\(plato.producto.id)")
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 2)
            }
        }
    }

    private func tarjeta(_ plato: PlatoInicio) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ProductoThumb(imagen: plato.producto.imagen, api: api, size: 120, esquina: 18)
                .overlay(alignment: .topLeading) {
                    Label("AR", systemImage: "cube.fill")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.thinMaterial, in: Capsule())
                        .padding(8)
                }
            Text(plato.producto.nombre).font(.subheadline.bold()).lineLimit(2, reservesSpace: true)
            Text(plato.restauranteNombre).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Text(Money.format(plato.producto.precio.value)).font(.subheadline.weight(.heavy))
        }
        .frame(width: 120)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Pídelo otra vez

struct PideloOtraVez: View {
    let restaurantes: [DemoRestaurante]
    let abrir: (DemoRestaurante) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pídelo otra vez").font(.title3.bold()).padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(restaurantes) { r in
                        Button { abrir(r) } label: {
                            HStack(spacing: 10) {
                                LogoRestaurante(simbolo: r.simbolo, color: r.color, tam: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.nombre).font(.subheadline.bold()).lineLimit(1)
                                    Label("Ver carta", systemImage: "arrow.clockwise")
                                        .font(.caption).foregroundStyle(Color.accentColor)
                                }
                            }
                            .padding(.vertical, 10)
                            .padding(.leading, 10)
                            .padding(.trailing, 16)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("reciente-\(r.slug)")
                    }
                }
                .padding(.horizontal)
            }
        }
    }
}

// MARK: - Cerca de ti

struct CercaDeTi: View {
    let locales: [(restaurante: DemoRestaurante, zona: GeocercaAR)]
    let distancias: [String: CLLocationDistance]
    let autorizado: Bool
    let buscando: Bool
    let error: String?
    let activar: () -> Void
    let abrir: (DemoRestaurante) -> Void

    private var ordenados: [(restaurante: DemoRestaurante, zona: GeocercaAR)] {
        locales.sorted { (distancias[$0.restaurante.slug] ?? .infinity) < (distancias[$1.restaurante.slug] ?? .infinity) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cerca de ti").font(.title3.bold())
            if !autorizado || distancias.isEmpty {
                Button(action: activar) {
                    HStack(spacing: 14) {
                        Image(systemName: "location.fill")
                            .font(.title2).foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                            .background(Color.blue, in: RoundedRectangle(cornerRadius: 16))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Ver qué tan lejos estás").font(.headline)
                            Text("Usa tu ubicación solo en este teléfono para ordenar los locales por distancia.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        if buscando { ProgressView() }
                    }
                    .padding(14)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
                }
                .buttonStyle(.plain)
                .disabled(buscando)
                .accessibilityIdentifier("activarUbicacionInicio")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(ordenados.enumerated()), id: \.element.restaurante.id) { i, item in
                        Button { abrir(item.restaurante) } label: { fila(item.restaurante, item.zona) }
                            .buttonStyle(.plain)
                        if i < ordenados.count - 1 { Divider().padding(.leading, 70) }
                    }
                }
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
            }
            if let error {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
        }
        .padding(.horizontal)
    }

    private func fila(_ r: DemoRestaurante, _ zona: GeocercaAR) -> some View {
        let metros = distancias[r.slug]
        let dentro = metros.map { $0 <= zona.radioMetros } ?? false
        return HStack(spacing: 12) {
            LogoRestaurante(simbolo: r.simbolo, color: r.color, tam: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(r.nombre).font(.headline)
                Text(dentro ? "Estás dentro: AR disponible" : r.rubro.titulo)
                    .font(.caption).foregroundStyle(dentro ? Color.green : Color.secondary)
            }
            Spacer(minLength: 0)
            if let metros {
                Text(GeocercaAR.formatear(metros: metros)).font(.subheadline.bold())
            }
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .padding(12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
