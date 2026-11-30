import SwiftUI

/// Guía para dueños de restaurantes: qué ofrece Adbana AR y los pasos para afiliar su local.
/// Es informativa; la configuración real se hace en el modo administrador (con PIN).
struct ComoAfiliarseView: View {
    @State private var pasoAbierto: Int? = 0
    @State private var irAdmin = false

    /// WhatsApp de Adbana (Perú, +51) con un mensaje inicial ya escrito.
    static let whatsappURL: URL = {
        var c = URLComponents(string: "https://wa.me/51999845339")!
        c.queryItems = [URLQueryItem(name: "text", value: "Hola, quiero afiliar mi restaurante a Adbana AR.")]
        return c.url!
    }()

    private struct Beneficio: Identifiable {
        let icono: String, titulo: String, detalle: String
        var id: String { titulo }
    }

    private struct Paso: Identifiable {
        let icono: String, titulo: String, detalle: String
        var id: String { titulo }
    }

    private let beneficios: [Beneficio] = [
        Beneficio(icono: "cube.fill", titulo: "Carta en 3D", detalle: "Tus platos a tamaño real, antes de pedir."),
        Beneficio(icono: "arkit", titulo: "AR en la mesa", detalle: "Solo dentro de tu local, gracias a la zona AR."),
        Beneficio(icono: "slider.horizontal.3", titulo: "A gusto del cliente", detalle: "Quitan ingredientes y lo ven en el 3D."),
        Beneficio(icono: "bell.badge.fill", titulo: "Pedidos en vivo", detalle: "Mesa, recojo o delivery con seguimiento."),
    ]

    private let pasos: [Paso] = [
        Paso(icono: "building.2", titulo: "Registra tu restaurante",
             detalle: "Crea tu local en el panel web de Adbana y carga tu carta: categorías, platos, precios y fotos."),
        Paso(icono: "cube.transparent", titulo: "Agrega los modelos 3D",
             detalle: "Asocia a cada plato su modelo 3D. Los platos sin modelo se muestran con su foto."),
        Paso(icono: "qrcode", titulo: "Imprime los QR de tus mesas",
             detalle: "Cada mesa tiene su QR. El cliente lo escanea y abre tu carta con la mesa ya elegida."),
        Paso(icono: "mappin.and.ellipse", titulo: "Fija la zona AR de tu local",
             detalle: "Estando dentro del restaurante, entra al modo administrador → \"Ubicación y AR de los locales\" y marca el centro y el radio."),
        Paso(icono: "checkmark.seal", titulo: "Activa la realidad aumentada",
             detalle: "Listo: dentro de la zona tus clientes ponen los platos sobre la mesa. Fuera de ella ven el visor 3D."),
    ]

    private let preguntas: [(String, String)] = [
        ("¿Qué ve un cliente fuera de mi local?",
         "El visor 3D del plato. La realidad aumentada solo se abre dentro de la zona que fijaste."),
        ("¿Puedo apagar la AR en algún momento?",
         "Sí. En \"Ubicación y AR de los locales\" puedes desactivarla sin borrar la zona."),
        ("¿Quién define precios y disponibilidad?",
         "Tu restaurante, desde el servidor de Adbana. La app nunca cambia el precio de un pedido."),
        ("¿Qué necesito para fijar la zona?",
         "Un iPhone con permiso de ubicación y estar físicamente dentro del local."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                cabecera
                seccionBeneficios
                seccionPasos
                seccionPreguntas
                llamadaAccion
            }
            .padding(.bottom, 32)
        }
        .background(Color(.systemBackground))
        .navigationTitle("Afilia tu restaurante")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $irAdmin) { AdminAccesoView() }
        .accessibilityIdentifier("comoAfiliarse")
    }

    // MARK: Secciones

    private var cabecera: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "storefront.fill")
                .font(.system(size: 40))
                .foregroundStyle(.white)
                .frame(width: 72, height: 72)
                .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 20))
            Text("Lleva tu carta a la realidad aumentada")
                .font(.title.weight(.heavy))
                .foregroundStyle(.white)
            Text("Tus clientes ven cada plato en 3D y a tamaño real sobre su mesa antes de pedir.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 26))
        .padding(.horizontal)
        .padding(.top, 8)
    }

    private var seccionBeneficios: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Qué obtienes").font(.title2.bold())
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(beneficios) { b in
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: b.icono)
                            .font(.title2)
                            .foregroundStyle(Color.accentColor)
                        Text(b.titulo).font(.headline)
                        Text(b.detalle).font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                    .padding(14)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(.horizontal)
    }

    private var seccionPasos: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Cómo afiliarte").font(.title2.bold())
                Spacer()
                Text("\(pasos.count) pasos").font(.subheadline).foregroundStyle(.secondary)
            }
            VStack(spacing: 0) {
                ForEach(Array(pasos.enumerated()), id: \.element.id) { i, paso in
                    filaPaso(i, paso, ultimo: i == pasos.count - 1)
                }
            }
        }
        .padding(.horizontal)
    }

    private func filaPaso(_ i: Int, _ paso: Paso, ultimo: Bool) -> some View {
        let abierto = pasoAbierto == i
        return HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Text("\(i + 1)")
                    .font(.headline)
                    .foregroundStyle(abierto ? Color.white : Color.accentColor)
                    .frame(width: 36, height: 36)
                    .background(abierto ? Color.accentColor : Color.accentColor.opacity(0.15), in: Circle())
                if !ultimo {
                    Rectangle().fill(Color.accentColor.opacity(0.25)).frame(width: 2).frame(maxHeight: .infinity)
                }
            }
            Button {
                withAnimation(.snappy) { pasoAbierto = abierto ? nil : i }
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label(paso.titulo, systemImage: paso.icono).font(.headline)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(abierto ? 180 : 0))
                    }
                    if abierto {
                        Text(paso.detalle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .padding(.bottom, ultimo ? 0 : 18)
                .padding(.top, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(abierto ? "Ocultar detalle" : "Ver detalle")
            .accessibilityIdentifier("pasoAfiliacion-\(i + 1)")
        }
    }

    private var seccionPreguntas: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Preguntas frecuentes").font(.title2.bold())
            VStack(spacing: 0) {
                ForEach(Array(preguntas.enumerated()), id: \.offset) { i, qa in
                    DisclosureGroup {
                        Text(qa.1)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 6)
                    } label: {
                        Text(qa.0).font(.subheadline.bold()).foregroundStyle(.primary)
                    }
                    .padding(14)
                    if i < preguntas.count - 1 { Divider().padding(.leading, 14) }
                }
            }
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
        }
        .padding(.horizontal)
    }

    private var llamadaAccion: some View {
        VStack(spacing: 10) {
            Link(destination: Self.whatsappURL) {
                Label("Solicitar afiliación por WhatsApp", systemImage: "message.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .foregroundStyle(.white)
                    .background(Color(red: 0.15, green: 0.68, blue: 0.38), in: RoundedRectangle(cornerRadius: 16))
            }
            .accessibilityIdentifier("solicitarWhatsApp")
            Text("Te respondemos por WhatsApp al +51 999 845 339.")
                .font(.caption).foregroundStyle(.secondary)
                .padding(.bottom, 8)

            Button { irAdmin = true } label: {
                Label("Ya estoy afiliado: configurar mi local", systemImage: "lock.shield")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .foregroundStyle(Color.accentColor)
                    .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("irConfigurarLocal")
            Text("La configuración del local requiere el PIN de administrador.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal)
    }
}
