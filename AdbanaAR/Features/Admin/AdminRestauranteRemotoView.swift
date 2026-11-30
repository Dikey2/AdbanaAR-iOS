import SwiftUI

/// Detalle de un restaurante publicado en el SaaS. Es de solo lectura: los datos se editan en el panel web
/// para que el cambio llegue a todos los clientes, no solo a este iPhone.
struct AdminRestauranteRemotoView: View {
    let slug: String
    @Environment(AppEnvironment.self) private var env
    @Environment(\.openURL) private var openURL

    var body: some View {
        let r = env.restaurantesRemotos.first { $0.slug == slug }
        let carta = env.cartasRemotas[slug]
        let conf = (carta?.restaurante ?? r?.carta.restaurante)?.configuracion
        Form {
            if let r {
                Section {
                    HStack(spacing: 12) {
                        LogoRestaurante(simbolo: r.simbolo, color: r.color, tam: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.nombre).font(.title3.bold())
                            Text([r.rubro?.titulo, r.lema].compactMap { $0 }.joined(separator: " · "))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Datos publicados") {
                    LabeledContent("Código", value: r.slug)
                    if let d = conf?.descripcion, !d.isEmpty { LabeledContent("Descripción", value: d) }
                    if let d = conf?.direccion, !d.isEmpty { LabeledContent("Dirección", value: d) }
                    if let h = conf?.horario, !h.isEmpty { LabeledContent("Horario", value: h) }
                    if let t = r.carta.restaurante.telefono { LabeledContent("Teléfono", value: t) }
                    LabeledContent("Modalidades", value: (carta?.restaurante ?? r.carta.restaurante).modalidades.map(\.titulo).joined(separator: ", "))
                }
            }
            Section {
                if let carta {
                    ForEach(carta.carta, id: \.identity) { categoria in
                        ForEach(categoria.productos) { p in
                            HStack(spacing: 12) {
                                ProductoThumb(imagen: p.imagen, api: env.api, size: 48, esquina: 10)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.nombre).font(.headline)
                                    Text("\(categoria.nombre) · \(p.modeloUSDZ != nil ? "Modelo 3D" : "Sin 3D")")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(Money.format(p.precio.value)).font(.subheadline.bold())
                                    if !p.disponible { Text("Agotado").font(.caption2).foregroundStyle(.red) }
                                }
                            }
                        }
                    }
                    if carta.carta.isEmpty { Text("La carta no tiene platos publicados.").foregroundStyle(.secondary) }
                } else {
                    ProgressView("Cargando carta…")
                }
            } header: { Text("Carta") }
            Section {
                Button {
                    openURL(env.api.baseURL.appendingPathComponent("panel"))
                } label: { Label("Editar en el panel web", systemImage: "safari") }
                NavigationLink { AfiliarRestauranteView() } label: { Label("Ubicación y AR del local", systemImage: "mappin.and.ellipse") }
            } footer: {
                Text("Nombre, platos, precios, stock, fotos y modelos 3D se cambian en el panel web y se reflejan aquí al actualizar.")
            }
        }
        .navigationTitle(r?.nombre ?? "Restaurante")
        .navigationBarTitleDisplayMode(.inline)
        .task { await env.cargarCartasRemotas() }
        .refreshable { await env.cargarCartasRemotas() }
    }
}
