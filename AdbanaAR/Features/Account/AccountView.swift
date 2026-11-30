import SwiftUI

struct AccountView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(FirebaseService.self) private var firebase
    @State private var resumen = ResumenPedidos()
    @State private var pedidoAbierto: PedidoSincronizado?

    var body: some View {
        NavigationStack {
            Form {
                firebaseSection
                if firebase.estado == .conectado {
                    pedidosSection
                }
                Section {
                    NavigationLink {
                        AdminAccesoView()
                    } label: {
                        Label(env.adminActivo ? "Modo administrador (activo)" : "Modo administrador", systemImage: "lock.shield")
                    }
                    .accessibilityIdentifier("abrirAdmin")
                } header: { Text("Para restaurantes") } footer: {
                    Text("Con PIN: restaurantes, platos, precios, disponibilidad, banners, ubicación y AR de los locales, y pedidos.")
                }
                Section("Acerca de") {
                    LabeledContent("Versión", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-")
                    LabeledContent("Entorno", value: AppConfig.environmentName)
                    NavigationLink("Créditos de modelos 3D") { CreditosView() }
                    NavigationLink {
                        AjustesAvanzadosView()
                    } label: { Label("Ajustes avanzados", systemImage: "gearshape.2") }
                    .accessibilityIdentifier("ajustesAvanzados")
                    Text("Los restaurantes del inicio son de muestra para la presentación: sus pedidos se procesan en este iPhone. Los restaurantes reales se abren con su QR o código.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Mi perfil")
            .navigationDestination(item: $pedidoAbierto) { p in
                TrackingView(slug: p.slug, pedidoId: p.pedidoId, estadoInicial: p.estado, totalInicial: p.total,
                             tipo: env.historial.registro(slug: p.slug, pedidoId: p.pedidoId)?.tipo,
                             restauranteNombre: p.restaurante)
            }
            .onAppear { resumen = ResumenPedidos(env.historial.fetch()) }
            .onChange(of: env.tab) { _, tab in if tab == .cuenta { resumen = ResumenPedidos(env.historial.fetch()) } }
            .animation(.snappy, value: firebase.estado)
        }
    }

    // MARK: Cuenta

    @ViewBuilder
    private var firebaseSection: some View {
        switch firebase.estado {
        case .noConfigurado:
            Section {
                Label("Firebase no configurado: agrega GoogleService-Info.plist (ver README).", systemImage: "exclamationmark.icloud")
                    .foregroundStyle(.orange)
            } header: { Text("Cuenta de cliente") }
        case .sinSesion:
            Section {
                FormularioAcceso(modoInicial: .ingresar, permiteInvitado: true)
            } header: { Text("Tu cuenta") } footer: {
                Text("Independiente de las cuentas del personal del restaurante (Laravel). Solo guarda tus datos personales en la app.")
            }
        case .conectado:
            Section {
                CabeceraPerfil(nombre: Saludo.nombre(firebase), email: firebase.email, esInvitado: firebase.esAnonimo)
                    .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 12, trailing: 16))
                EstadisticasPerfil(resumen: resumen)
                    .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 12, trailing: 12))
                Button("Cerrar sesión", role: .destructive) { firebase.salir() }
                    .accessibilityIdentifier("cerrarSesion")
            }
            if firebase.esAnonimo {
                Section {
                    FormularioAcceso(modoInicial: .crear, permiteInvitado: false, soloCrear: true)
                } header: {
                    Label("Guarda tu cuenta", systemImage: "icloud.and.arrow.up")
                } footer: {
                    Text("Agrega un correo a tu sesión de invitado para no perder tus pedidos si cambias de teléfono.")
                }
            }
        }
    }

    // MARK: Pedidos sincronizados

    private var pedidosSection: some View {
        Section {
            if firebase.pedidos.isEmpty {
                Label("Aún no hay pedidos sincronizados.", systemImage: "tray")
                    .foregroundStyle(.secondary)
            }
            ForEach(firebase.pedidos) { p in
                Button { pedidoAbierto = p } label: { FilaPedidoSincronizado(pedido: p) }
                    .buttonStyle(.plain)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        } header: { Text("Mis pedidos en tiempo real") } footer: {
            Text("Copia personal para tus dispositivos. El estado oficial siempre proviene del restaurante.")
        }
    }
}

// MARK: - Formulario de acceso

private struct FormularioAcceso: View {
    enum Modo: String, CaseIterable, Identifiable {
        case ingresar = "Ingresar"
        case crear = "Crear cuenta"
        var id: String { rawValue }
    }

    private enum Campo: Hashable { case correo, clave, confirmar }

    @Environment(FirebaseService.self) private var firebase
    @State private var modo: Modo
    @State private var email = ""
    @State private var password = ""
    @State private var confirmar = ""
    @State private var verClave = false
    @State private var trabajando = false
    @State private var aviso: String?
    @FocusState private var foco: Campo?
    let permiteInvitado: Bool
    let soloCrear: Bool

    init(modoInicial: Modo, permiteInvitado: Bool, soloCrear: Bool = false) {
        _modo = State(initialValue: modoInicial)
        self.permiteInvitado = permiteInvitado
        self.soloCrear = soloCrear
    }

    private var correoValido: Bool {
        email.range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]{2,}$"#, options: .regularExpression) != nil
    }

    private var claveValida: Bool { password.count >= 6 }
    private var coinciden: Bool { modo == .ingresar || password == confirmar }
    private var puedeEnviar: Bool { correoValido && claveValida && coinciden && !trabajando }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !soloCrear {
                Picker("Acción", selection: $modo) {
                    ForEach(Modo.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("modoAcceso")
                .onChange(of: modo) { aviso = nil; firebase.ultimoError = nil; confirmar = "" }
            }

            campo(icono: "envelope", valido: email.isEmpty ? nil : correoValido) {
                TextField("Correo", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($foco, equals: .correo)
                    .submitLabel(.next)
                    .onSubmit { foco = .clave }
                    .accessibilityIdentifier("campoCorreo")
            }

            campo(icono: "lock", valido: password.isEmpty ? nil : claveValida) {
                Group {
                    if verClave {
                        TextField("Contraseña (mín. 6)", text: $password)
                    } else {
                        SecureField("Contraseña (mín. 6)", text: $password)
                    }
                }
                .textContentType(modo == .crear ? .newPassword : .password)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($foco, equals: .clave)
                .submitLabel(modo == .crear ? .next : .go)
                .onSubmit { modo == .crear ? (foco = .confirmar) : enviar() }
                .accessibilityIdentifier("campoClave")
                Button { verClave.toggle() } label: {
                    Image(systemName: verClave ? "eye.slash" : "eye").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(verClave ? "Ocultar contraseña" : "Mostrar contraseña")
            }

            if modo == .crear {
                FuerzaClave(clave: password)
                campo(icono: "lock.rotation", valido: confirmar.isEmpty ? nil : coinciden) {
                    Group {
                        if verClave {
                            TextField("Confirmar contraseña", text: $confirmar)
                        } else {
                            SecureField("Confirmar contraseña", text: $confirmar)
                        }
                    }
                    .textContentType(.newPassword)
                    .textInputAutocapitalization(.never)
                    .focused($foco, equals: .confirmar)
                    .submitLabel(.go)
                    .onSubmit(enviar)
                    .accessibilityIdentifier("campoConfirmar")
                }
                if !confirmar.isEmpty && !coinciden {
                    Text("Las contraseñas no coinciden.").font(.caption).foregroundStyle(.red)
                }
            }

            Button(action: enviar) {
                HStack {
                    if trabajando { ProgressView().tint(.white) }
                    Text(textoBoton).font(.headline)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .foregroundStyle(.white)
                .background(puedeEnviar ? Color.accentColor : Color.gray.opacity(0.4), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .disabled(!puedeEnviar)
            .accessibilityIdentifier("botonAcceso")

            if modo == .ingresar {
                Button("¿Olvidaste tu contraseña?", action: recuperar)
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.borderless)
                    .disabled(trabajando)
                    .accessibilityIdentifier("olvideClave")
            }

            if let e = firebase.ultimoError {
                Label(e, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote).foregroundStyle(.red)
                    .transition(.opacity)
            }
            if let aviso {
                Label(aviso, systemImage: "checkmark.circle.fill")
                    .font(.footnote).foregroundStyle(.green)
                    .transition(.opacity)
            }

            if permiteInvitado {
                HStack {
                    VStack { Divider() }
                    Text("o").font(.footnote).foregroundStyle(.secondary)
                    VStack { Divider() }
                }
                Button {
                    Task { trabajando = true; await firebase.entrarAnonimo(); trabajando = false }
                } label: {
                    Label("Continuar como invitado", systemImage: "person.fill.questionmark")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .disabled(trabajando)
                .accessibilityIdentifier("continuarInvitado")
            }
        }
        .padding(.vertical, 6)
        .animation(.snappy, value: modo)
        .animation(.snappy, value: firebase.ultimoError)
        .sensoryFeedback(.error, trigger: firebase.ultimoError) { _, nuevo in nuevo != nil }
        .sensoryFeedback(.success, trigger: aviso) { _, nuevo in nuevo != nil }
    }

    private var textoBoton: String {
        if soloCrear { return "Guardar cuenta" }
        return modo == .ingresar ? "Ingresar" : "Crear cuenta"
    }

    @ViewBuilder
    private func campo<Contenido: View>(icono: String, valido: Bool?, @ViewBuilder contenido: () -> Contenido) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icono).foregroundStyle(.secondary).frame(width: 22)
            contenido()
            if let valido {
                Image(systemName: valido ? "checkmark.circle.fill" : "exclamationmark.circle")
                    .foregroundStyle(valido ? Color.green : Color.orange)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 48)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
        .animation(.snappy, value: valido)
    }

    private func enviar() {
        guard puedeEnviar else { return }
        foco = nil
        aviso = nil
        Task {
            trabajando = true
            if modo == .ingresar {
                await firebase.entrar(email: email, password: password)
            } else {
                await firebase.crearCuenta(email: email, password: password)
            }
            trabajando = false
            if firebase.ultimoError == nil { password = ""; confirmar = "" }
        }
    }

    private func recuperar() {
        aviso = nil
        guard correoValido else {
            firebase.ultimoError = "Escribe tu correo arriba para enviarte el enlace."
            foco = .correo
            return
        }
        Task {
            trabajando = true
            if await firebase.restablecerContrasena(email: email) {
                aviso = "Te enviamos un enlace a \(email) para cambiar tu contraseña."
            }
            trabajando = false
        }
    }
}

/// Barra de seguridad de la contraseña (longitud, números, mayúsculas y símbolos).
private struct FuerzaClave: View {
    let clave: String

    private var nivel: Int {
        guard !clave.isEmpty else { return 0 }
        var n = clave.count >= 6 ? 1 : 0
        if clave.count >= 10 { n += 1 }
        if clave.contains(where: \.isNumber) && clave.contains(where: \.isLetter) { n += 1 }
        if clave.contains(where: \.isUppercase) || clave.contains(where: { !$0.isLetter && !$0.isNumber }) { n += 1 }
        return max(n, 1)
    }

    private var info: (texto: String, color: Color) {
        switch nivel {
        case 0, 1: return ("Débil", .red)
        case 2: return ("Aceptable", .orange)
        case 3: return ("Buena", .yellow)
        default: return ("Fuerte", .green)
        }
    }

    var body: some View {
        if !clave.isEmpty {
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    ForEach(0..<4) { i in
                        Capsule()
                            .fill(i < nivel ? info.color : Color(.tertiarySystemFill))
                            .frame(height: 5)
                    }
                }
                Text(info.texto).font(.caption.bold()).foregroundStyle(info.color)
            }
            .animation(.snappy, value: nivel)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Seguridad de la contraseña: \(info.texto)")
        }
    }
}

// MARK: - Perfil

/// Números del historial local de pedidos de este teléfono.
struct ResumenPedidos: Equatable {
    var total = 0
    var activos = 0
    var restaurantes = 0

    init() {}

    init(_ pedidos: [HistorialRegistro]) {
        total = pedidos.count
        activos = pedidos.filter { !$0.status.isFinal }.count
        restaurantes = Set(pedidos.map(\.slug)).count
    }
}

private struct CabeceraPerfil: View {
    let nombre: String?
    let email: String?
    let esInvitado: Bool

    private var inicial: String { (nombre?.first).map { String($0).uppercased() } ?? "?" }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.accentColor.gradient)
                if esInvitado {
                    Image(systemName: "person.fill").font(.title).foregroundStyle(.white)
                } else {
                    Text(inicial).font(.title.bold()).foregroundStyle(.white)
                }
            }
            .frame(width: 64, height: 64)
            VStack(alignment: .leading, spacing: 4) {
                Text(esInvitado ? "Invitado" : (nombre ?? "Mi cuenta")).font(.title3.bold())
                if let email, !esInvitado {
                    Text(email).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Label(esInvitado ? "Sesión de invitado" : "Cuenta con correo",
                      systemImage: esInvitado ? "person.crop.circle.badge.questionmark" : "checkmark.seal.fill")
                    .font(.caption.bold())
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .foregroundStyle(esInvitado ? Color.orange : Color.green)
                    .background((esInvitado ? Color.orange : Color.green).opacity(0.15), in: Capsule())
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cabeceraPerfil")
    }
}

private struct EstadisticasPerfil: View {
    let resumen: ResumenPedidos

    var body: some View {
        HStack(spacing: 10) {
            dato(resumen.total, "Pedidos", "bag.fill")
            dato(resumen.activos, "Activos", "clock.fill")
            dato(resumen.restaurantes, "Restaurantes", "storefront.fill")
        }
    }

    private func dato(_ valor: Int, _ titulo: String, _ icono: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icono).foregroundStyle(Color.accentColor)
            Text("\(valor)").font(.title2.bold()).contentTransition(.numericText())
            Text(titulo).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

private struct FilaPedidoSincronizado: View {
    let pedido: PedidoSincronizado

    var body: some View {
        let estado = OrderStatus(raw: pedido.estado)
        HStack(spacing: 12) {
            Image(systemName: estado.icono)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(estado.color, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(pedido.restaurante).font(.subheadline.bold()).lineLimit(1)
                Text("Pedido #\(pedido.pedidoId) · \(estado.titulo)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text(Money.format(Decimal(string: pedido.total) ?? 0)).font(.subheadline.bold())
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Abre el seguimiento del pedido")
    }
}

extension OrderStatus {
    var color: Color {
        switch self {
        case .pendiente: return .gray
        case .confirmado: return .blue
        case .preparando: return .orange
        case .listo: return .teal
        case .entregado: return .green
        case .cancelado: return .red
        }
    }
}

extension PedidoSincronizado: Hashable {
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// MARK: - Ajustes avanzados

private struct AjustesAvanzadosView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var urlServidor = ""
    @State private var mensajeURL: String?

    var body: some View {
        Form {
            Section {
                TextField("URL del servidor", text: $urlServidor)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                Button("Guardar servidor") {
                    mensajeURL = env.updateBaseURL(urlServidor) ?? "Servidor actualizado: \(env.api.baseURL.absoluteString)"
                }
                if let mensajeURL { Text(mensajeURL).font(.footnote) }
            } header: { Text("Servidor Adbana") } footer: {
                Text("Vacío = valor de configuración (\(AppConfig.bundleBaseURL().absoluteString)). Los servidores remotos requieren HTTPS.")
            }
        }
        .navigationTitle("Ajustes avanzados")
        .onAppear { urlServidor = env.preferences.apiBaseURL ?? "" }
    }
}
