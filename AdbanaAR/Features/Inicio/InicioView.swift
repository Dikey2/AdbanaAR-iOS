import CoreLocation
import SwiftUI

/// Pantalla de inicio estilo app de delivery: cabecera de marca con buscador y carrusel,
/// accesos rápidos, platos en AR y lista de restaurantes con carta 3D filtrable por rubro.
/// Los restaurantes listados aquí son de demostración (ficticios) y la interfaz lo indica;
/// los restaurantes reales se abren con su código o el QR de la mesa.
struct InicioView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(CartStore.self) private var cart
    var onVerCarrito: () -> Void = {}

    @State private var busqueda = ""
    @State private var rubro: Rubro?
    @State private var abrirCarta = false
    @State private var conectar = false
    @State private var afiliar = false
    @State private var filtro: FiltroRapido?
    @State private var pedidoActivo: HistorialRegistro?
    @State private var pedidoAbierto: HistorialRegistro?
    @State private var recientes: [DemoRestaurante] = []
    @State private var platoAbierto: PlatoInicio?
    @State private var distancias: [String: CLLocationDistance] = [:]
    @State private var buscandoUbicacion = false
    @State private var errorUbicacion: String?
    @AppStorage("inicio.guiaOculta") private var guiaOculta = false

    private var restaurantes: [DemoRestaurante] {
        env.restaurantes().filter { rubro == nil || $0.rubro == rubro }
    }

    /// Platos con escaneo 3D/AR de todos los restaurantes visibles.
    private var platosAR: [PlatoInicio] {
        env.restaurantes().flatMap { r in
            r.carta.carta.flatMap(\.productos)
                .filter(\.disponible)
                .map { PlatoInicio(slug: r.slug, restauranteNombre: r.nombre, producto: $0) }
                .filter(\.tieneModelo)
        }
    }

    /// Locales con zona AR configurada (servidor o afiliación en este dispositivo).
    private var localesConUbicacion: [(restaurante: DemoRestaurante, zona: GeocercaAR)] {
        _ = env.versionGeocercas
        return env.restaurantes().compactMap { r in
            env.geocerca(slug: r.slug, configuracion: r.carta.restaurante.configuracion).map { (r, $0) }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        cabecera
                        FiltrosRapidos(seleccion: $filtro).padding(.top, -12)
                        if busqueda.isEmpty && filtro == nil {
                            if let pedidoActivo {
                                TarjetaPedidoEnCurso(registro: pedidoActivo) { pedidoAbierto = pedidoActivo }
                                    .padding(.horizontal)
                            }
                            accesosRapidos(proxy)
                            if !guiaOculta {
                                GuiaComoFunciona { withAnimation(.snappy) { guiaOculta = true } }
                                    .padding(.horizontal)
                            }
                            if !platosAR.isEmpty {
                                CarruselPlatosAR(platos: platosAR, api: env.api, abrir: abrir(plato:))
                            }
                            if !recientes.isEmpty {
                                PideloOtraVez(restaurantes: recientes, abrir: abrir)
                            }
                            if !localesConUbicacion.isEmpty {
                                CercaDeTi(locales: localesConUbicacion, distancias: distancias,
                                          autorizado: env.ubicacion.autorizado, buscando: buscandoUbicacion,
                                          error: errorUbicacion, activar: { Task { await calcularDistancias() } },
                                          abrir: abrir)
                            }
                            listaRestaurantes.id("lista")
                            pieDemo
                        } else {
                            resultados
                        }
                    }
                    .padding(.bottom, 32)
                }
                .scrollDismissesKeyboard(.immediately)
                .background(Color(.systemBackground))
                .ignoresSafeArea(edges: .top)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $abrirCarta) { CartaView() }
            .navigationDestination(isPresented: $conectar) { RestaurantPickerView() }
            .navigationDestination(isPresented: $afiliar) { ComoAfiliarseView() }
            .navigationDestination(item: $platoAbierto) { plato in
                ProductoDetailView(producto: plato.producto, slug: plato.slug)
            }
            .navigationDestination(item: $pedidoAbierto) { r in
                TrackingView(slug: r.slug, pedidoId: r.pedidoId, estadoInicial: r.estado, totalInicial: r.total,
                             tipo: r.tipo, restauranteNombre: r.restauranteNombre)
            }
            .onAppear(perform: recargar)
            .onChange(of: env.tab) { _, tab in if tab == .inicio { recargar() } }
            .task {
                // Si el permiso ya estaba concedido, muestra las distancias sin volver a preguntar.
                if env.ubicacion.autorizado && !localesConUbicacion.isEmpty { await calcularDistancias() }
            }
        }
    }

    /// Lee del historial local el pedido activo más reciente y los últimos restaurantes con pedidos.
    private func recargar() {
        let pedidos = env.historial.fetch()
        pedidoActivo = pedidos.first { !$0.status.isFinal }
        var vistos = Set<String>()
        recientes = pedidos.compactMap { p -> DemoRestaurante? in
            guard vistos.insert(p.slug).inserted else { return nil }
            return env.restaurante(slug: p.slug)
        }
        .prefix(6).map { $0 }
    }

    private func calcularDistancias() async {
        buscandoUbicacion = true
        defer { buscandoUbicacion = false }
        do {
            let aqui = try await env.ubicacion.ubicacionActual()
            var nuevas: [String: CLLocationDistance] = [:]
            for (r, zona) in localesConUbicacion {
                nuevas[r.slug] = aqui.distance(from: CLLocation(latitude: zona.latitud, longitude: zona.longitud))
            }
            distancias = nuevas
            errorUbicacion = nil
        } catch {
            errorUbicacion = error.localizedDescription
        }
    }

    private func abrir(plato: PlatoInicio) {
        if let r = env.restaurante(slug: plato.slug) { env.activate(carta: r.carta, mesaCodigo: nil) }
        platoAbierto = plato
    }

    private func abrir(_ r: DemoRestaurante) {
        env.activate(carta: r.carta, mesaCodigo: nil)
        abrirCarta = true
    }

    // MARK: Cabecera

    private var cabecera: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 18) {
                Button { conectar = true } label: {
                    HStack(spacing: 6) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Carta en realidad aumentada").font(.caption.weight(.medium)).opacity(0.85)
                            Text("Adbana AR").font(.title2.weight(.heavy))
                        }
                        Image(systemName: "chevron.down").font(.subheadline.bold())
                    }
                }
                .accessibilityLabel("Conectar con un restaurante")
                Spacer()
                Button { conectar = true } label: { Image(systemName: "qrcode.viewfinder") }
                    .accessibilityLabel("Escanear QR de la mesa")
                Button(action: onVerCarrito) {
                    Image(systemName: "cart")
                        .overlay(alignment: .topTrailing) {
                            if cart.totalUnits > 0 {
                                Text("\(cart.totalUnits)")
                                    .font(.caption2.bold())
                                    .foregroundStyle(Color.accentColor)
                                    .padding(4)
                                    .background(.white, in: Circle())
                                    .offset(x: 10, y: -8)
                            }
                        }
                }
                .accessibilityLabel("Carrito")
            }
            .font(.title2)
            .foregroundStyle(.white)

            Text(Saludo.texto(nombre: Saludo.nombre(env.firebase)))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .accessibilityIdentifier("saludoInicio")

            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Restaurantes y platos", text: $busqueda)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .accessibilityIdentifier("buscarInicio")
                if !busqueda.isEmpty {
                    Button { busqueda = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                }
            }
            .padding(.horizontal, 18)
            .frame(height: 48)
            .background(Color(.systemBackground), in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 8, y: 3)

            if busqueda.isEmpty, env.banners.contains(where: \.visible) { CarruselPromos(promos: env.banners.filter(\.visible)) }
        }
        .padding(.horizontal)
        .padding(.top, 60)
        .padding(.bottom, 18)
        .background {
            UnevenRoundedRectangle(bottomLeadingRadius: 28, bottomTrailingRadius: 64)
                .fill(Color.accentColor.gradient)
        }
    }

    // MARK: Accesos

    /// Una sola fila con lo esencial: escanear la mesa, ver locales, postres y afiliar un local.
    private func accesosRapidos(_ proxy: ScrollViewProxy) -> some View {
        HStack(alignment: .top, spacing: 8) {
            AccesoRapido(titulo: "Escanear QR", icono: "qrcode.viewfinder", color: .accentColor) { conectar = true }
                .accessibilityIdentifier("conectarRestaurante")
            AccesoRapido(titulo: "Restaurantes", icono: "fork.knife", color: .orange) {
                withAnimation { rubro = nil; proxy.scrollTo("lista", anchor: .top) }
            }
            .accessibilityIdentifier("accesoRestaurantes")
            AccesoRapido(titulo: "Postres", icono: "birthday.cake", color: .pink) {
                withAnimation { rubro = .postres; proxy.scrollTo("lista", anchor: .top) }
            }
            .accessibilityIdentifier("accesoPostres")
            AccesoRapido(titulo: "Afilia tu local", icono: "storefront", color: Color(hex: 0x2F3A4A)) { afiliar = true }
                .accessibilityIdentifier("afiliarDesdeInicio")
        }
        .padding(.horizontal)
    }

    private var rubros: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ChipRubro(titulo: "Todos", foto: nil, seleccionada: rubro == nil) {
                    withAnimation(.snappy) { rubro = nil }
                }
                ForEach(Rubro.allCases) { r in
                    ChipRubro(titulo: r.titulo, foto: r.foto, seleccionada: rubro == r) {
                        withAnimation(.snappy) { rubro = (rubro == r ? nil : r) }
                    }
                    .accessibilityIdentifier("rubro-\(r.rawValue)")
                }
            }
            .padding(.horizontal)
        }
    }

    /// Título, chips de rubro y tarjetas: los rubros filtran esta misma lista.
    private var listaRestaurantes: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(rubro?.titulo ?? "Restaurantes con carta 3D").font(.title3.bold())
                Text("Mira cada plato en 3D a escala real antes de pedir")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            rubros
            VStack(spacing: 14) {
                ForEach(restaurantes) { r in
                    Button { abrir(r) } label: { TarjetaRestaurante(restaurante: r) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("restaurante-\(r.slug)")
                }
            }
            .padding(.horizontal)
        }
    }

    private var pieDemo: some View {
        Button {
            env.activate(carta: DemoCatalog.carta, mesaCodigo: nil)
            abrirCarta = true
        } label: {
            Label("Carta de pruebas técnicas", systemImage: "wrench.and.screwdriver")
                .font(.footnote)
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("modoDemo")
    }

    // MARK: Búsqueda

    private var resultados: some View {
        let texto = busqueda.trimmingCharacters(in: .whitespaces)
        let platos = env.restaurantes().flatMap { r in
            r.carta.carta.flatMap(\.productos)
                .filter { texto.isEmpty || $0.nombre.localizedCaseInsensitiveContains(texto) }
                .filter { filtro?.acepta($0, de: r) ?? true }
                .map { (r, $0) }
        }
        let locales = env.restaurantes().filter { r in
            let coincide = texto.isEmpty || r.nombre.localizedCaseInsensitiveContains(texto)
                || r.rubro.titulo.localizedCaseInsensitiveContains(texto)
            let pasaFiltro = filtro.map { f in r.carta.carta.contains { $0.productos.contains { f.acepta($0, de: r) } } } ?? true
            return coincide && pasaFiltro
        }
        return VStack(alignment: .leading, spacing: 14) {
            if locales.isEmpty && platos.isEmpty {
                if texto.isEmpty {
                    ContentUnavailableView("Sin resultados", systemImage: "line.3.horizontal.decrease.circle",
                                           description: Text("Ningún plato cumple el filtro \"\(filtro?.titulo ?? "")\"."))
                } else {
                    ContentUnavailableView.search(text: texto)
                }
            }
            if !locales.isEmpty {
                Text("Locales").font(.title3.bold())
                ForEach(locales) { r in
                    Button { abrir(r) } label: { TarjetaRestaurante(restaurante: r) }.buttonStyle(.plain)
                }
            }
            if !platos.isEmpty {
                Text("Platos").font(.title3.bold())
                ForEach(platos, id: \.1.id) { r, p in
                    Button { abrir(plato: PlatoInicio(slug: r.slug, restauranteNombre: r.nombre, producto: p)) } label: {
                        HStack(spacing: 12) {
                            ProductoThumb(imagen: p.imagen, api: env.api, size: 64, esquina: 14)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.nombre).font(.headline)
                                Text(r.nombre).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(Money.format(p.precio.value)).font(.subheadline.bold())
                                if p.modeloUSDZ != nil || p.modelo3D != nil {
                                    Label("AR", systemImage: "cube.fill").font(.caption2.bold()).foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal)
    }
}

// MARK: - Componentes

/// Carrusel de la cabecera. Solo describe funciones reales de la app (no hay promociones ni descuentos).
struct CarruselPromos: View {
    let promos: [Banner]
    @State private var actual = 0
    private let reloj = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView(selection: $actual) {
            ForEach(Array(promos.enumerated()), id: \.offset) { i, p in
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(p.antetitulo).font(.caption.bold())
                        Text(p.titulo).font(.title3.weight(.heavy)).lineLimit(2).minimumScaleFactor(0.8)
                        Text(p.detalle).font(.footnote).lineLimit(2)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let img = UIImage(named: p.foto) {
                        Image(uiImage: img).resizable().scaledToFit()
                            .frame(width: 96)
                            .shadow(color: .black.opacity(0.3), radius: 10, y: 8)
                    }
                }
                .padding(.bottom, 24)
                .tag(i)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .frame(height: 130)
        .onReceive(reloj) { _ in guard !promos.isEmpty else { return }; withAnimation { actual = (actual + 1) % promos.count } }
    }
}

/// Botón compacto de la fila de accesos rápidos: icono en cuadro de color y nombre corto.
struct AccesoRapido: View {
    let titulo: String
    let icono: String
    let color: Color
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            VStack(spacing: 6) {
                Image(systemName: icono)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(color.gradient, in: RoundedRectangle(cornerRadius: 18))
                Text(titulo)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

/// Chip de rubro con miniatura; filtra la lista de restaurantes.
struct ChipRubro: View {
    let titulo: String
    let foto: String?
    var seleccionada = false
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            HStack(spacing: 6) {
                if let foto, let img = UIImage(named: foto) {
                    Image(uiImage: img).resizable().scaledToFit().frame(width: 26, height: 26)
                }
                Text(titulo).font(.subheadline.weight(.semibold)).lineLimit(1)
            }
            .padding(.leading, foto == nil ? 14 : 8)
            .padding(.trailing, 14)
            .frame(height: 38)
            .foregroundStyle(seleccionada ? Color.white : Color.primary)
            .background(seleccionada ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(seleccionada ? .isSelected : [])
    }
}

struct TarjetaRestaurante: View {
    let restaurante: DemoRestaurante

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                LinearGradient(colors: [restaurante.color.opacity(0.85), restaurante.color.opacity(0.5)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                if let img = UIImage(named: restaurante.portada) {
                    Image(uiImage: img).resizable().scaledToFit()
                        .padding(.vertical, 12)
                        .shadow(color: .black.opacity(0.35), radius: 10, y: 8)
                }
            }
            .frame(height: 120)
            .overlay(alignment: .topLeading) {
                Label("Carta 3D", systemImage: "cube.fill")
                    .font(.caption.bold())
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(.thinMaterial, in: Capsule())
                    .padding(10)
            }

            HStack(spacing: 12) {
                LogoRestaurante(simbolo: restaurante.simbolo, color: restaurante.color, tam: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(restaurante.nombre).font(.headline)
                    Text("\(restaurante.rubro.titulo) · \(restaurante.lema)")
                        .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if let h = restaurante.carta.restaurante.configuracion?.horario {
                    Label(h, systemImage: "clock").font(.caption).foregroundStyle(.secondary).labelStyle(.titleOnly)
                }
            }
            .padding(12)
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color(.separator).opacity(0.4)))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 4)
        .accessibilityElement(children: .combine)
    }
}
