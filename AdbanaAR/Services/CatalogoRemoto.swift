import Foundation

/// Restaurantes publicados en el SaaS Adbana (`GET /api/restaurantes`) convertidos al modelo del inicio.
/// La carta completa se descarga al abrir cada restaurante, así precios, stock y modelos 3D siempre están al día.
enum CatalogoRemoto {
    static let colorPorDefecto: UInt32 = 0x2F3A4A

    static func restaurante(_ r: RestauranteResumenDTO) -> DemoRestaurante {
        let conf = r.configuracion
        let rubro = conf?.rubro.flatMap(Rubro.init(rawValue:))
        let lema = conf?.lema?.nilSiVacio ?? conf?.descripcion?.nilSiVacio ?? "Carta digital Adbana"
        let restauranteDTO = RestauranteDTO(nombre: r.nombre, slug: r.slug, telefono: r.telefono, configuracion: conf)
        return DemoRestaurante(
            slug: r.slug, nombre: r.nombre, rubro: rubro, lema: lema,
            simbolo: rubro?.simbolo ?? "fork.knife",
            colorHex: conf?.color.flatMap(colorHex) ?? colorPorDefecto,
            portada: conf?.portada?.nilSiVacio ?? rubro?.foto ?? "",
            carta: CartaResponse(restaurante: restauranteDTO, carta: [], mesas: nil, mesa: nil),
            remoto: true)
    }

    /// "#RRGGBB" → 0xRRGGBB. Devuelve nil si el formato no es válido.
    static func colorHex(_ texto: String) -> UInt32? {
        var t = texto.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("#") { t.removeFirst() }
        guard t.count == 6, let valor = UInt32(t, radix: 16) else { return nil }
        return valor
    }
}

extension Rubro {
    /// Símbolo SF del logo cuando el restaurante no tiene uno propio.
    var simbolo: String {
        switch self {
        case .pollerias: return "flame.fill"
        case .hamburguesas: return "takeoutbag.and.cup.and.straw.fill"
        case .pizzas: return "fork.knife"
        case .pescados: return "fish.fill"
        case .asiatica: return "leaf.circle.fill"
        case .postres: return "birthday.cake.fill"
        case .frutas: return "leaf.fill"
        }
    }
}

private extension String {
    var nilSiVacio: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}

extension AppEnvironment {
    /// Descarga la primera página de restaurantes publicados. Si falla, conserva la lista anterior.
    func cargarRestaurantesRemotos() async {
        do {
            let pagina: PaginaRestaurantes = try await api.send(Endpoints.restaurantes(q: nil))
            restaurantesRemotos = pagina.data
                .filter { !DemoCatalog.esDemo($0.slug) }
                .map(CatalogoRemoto.restaurante)
            errorRestaurantesRemotos = nil
        } catch is CancellationError {
        } catch let e as APIError {
            errorRestaurantesRemotos = e.userMessage
        } catch {
            errorRestaurantesRemotos = "No se pudo cargar los restaurantes del servidor."
        }
    }

    /// Descarga en paralelo la carta de cada restaurante del SaaS (para el panel de administración).
    func cargarCartasRemotas() async {
        let slugs = restaurantesRemotos.map(\.slug)
        let cliente = api
        let resultado = await withTaskGroup(of: (String, CartaResponse?).self) { grupo in
            for slug in slugs {
                grupo.addTask { (slug, try? await cliente.send(Endpoints.carta(slug: slug)) as CartaResponse) }
            }
            var cartas: [String: CartaResponse] = [:]
            for await (slug, carta) in grupo { if let carta { cartas[slug] = carta } }
            return cartas
        }
        // Conserva la última carta conocida si una descarga falla.
        var nuevas = cartasRemotas.filter { slugs.contains($0.key) }
        nuevas.merge(resultado) { _, nueva in nueva }
        cartasRemotas = nuevas
    }

    /// Descarga la carta real del restaurante del SaaS y la deja activa.
    func abrirRemoto(slug: String) async throws {
        let carta: CartaResponse = try await api.send(Endpoints.carta(slug: slug))
        activate(carta: carta, mesaCodigo: nil)
    }
}
