import SwiftUI

// MARK: - Ajustes

struct SettingsView: View {
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var manage = false
    @State private var confirmLogout = false
    @State private var confirmAutoDelete = false
    @AppStorage(PlaybackPrefs.audioKey) private var prefAudio = PlaybackPrefs.audioDefault
    @AppStorage(PlaybackPrefs.subsKey) private var prefSubs = ""
    @AppStorage(PlaybackPrefs.autoNextKey) private var prefAutoNext = true
    @AppStorage(DownloadPrefs.wifiOnlyKey) private var wifiOnly = true
    @AppStorage(DownloadPrefs.autoDeleteKey) private var autoDelete = false
    @AppStorage(ThemeStore.decorKey) private var decor = true
    @AppStorage(ProgramReminders.leadKey) private var remindLead = 5
    @AppStorage(Telemetry.enabledKey) private var telemetryOn = true
    @ObservedObject private var theme = ThemeStore.shared
    @ObservedObject private var alerts = ProgramReminders.shared

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let m3u = session.creds?.m3u {
                        LabeledContent("Lista M3U", value: URL(string: m3u)?.host ?? m3u)
                    } else {
                        LabeledContent("Usuario", value: session.creds?.user ?? "-")
                        LabeledContent("Servidor", value: session.creds?.usesDefaultServer == true ? "Carraca" : (session.creds?.server ?? "-"))
                    }
                    if let exp = session.account?.expDate {
                        LabeledContent("Caduca", value: exp.formatted(date: .long, time: .omitted))
                    }
                    if let max = session.account?.maxConnections {
                        LabeledContent("Conexiones", value: String(max))
                    }
                } header: {
                    Text("Cuenta")
                } footer: {
                    if session.remoteResume {
                        Text("\"Seguir viendo\" se sincroniza con el servidor de tu cuenta: lo que empiezas en la tele lo continúas aquí.")
                    }
                }
                if !Flavor.isPrivate && Store.paywallEnabled {
                    Section("Suscripción") {
                        LabeledContent("Carraca Premium", value: store.isPremium ? "Activa" : "No activa")
                        if let e = store.expiration {
                            LabeledContent(store.willRenew ? "Se renueva" : "Termina",
                                           value: e.formatted(date: .long, time: .omitted))
                        }
                        Button("Gestionar suscripción") { manage = true }
                        Button("Canjear código") { Task { await store.redeemCode() } }
                        Button("Restaurar compras") { Task { await store.restore() } }
                    }
                }
                Section {
                    Picker("Idioma de audio", selection: $prefAudio) {
                        Text("El que venga").tag("")
                        Text("Castellano").tag("castellano")
                        Text("Latino").tag("latino")
                        Text("Inglés").tag("ingles")
                    }
                    Picker("Subtítulos", selection: $prefSubs) {
                        Text("Como vengan").tag("")
                        Text("Desactivados").tag("off")
                        Text("Castellano").tag("castellano")
                        Text("Inglés").tag("ingles")
                        Text("Solo forzados").tag("forzados")
                    }
                    Toggle("Siguiente capítulo automático", isOn: $prefAutoNext)
                } header: {
                    Text("Reproducción")
                } footer: {
                    Text("Si el vídeo trae ese idioma o subtítulo, se pone solo al empezar.")
                }
                Section {
                    Picker("Avisar antes", selection: $remindLead) {
                        ForEach(ProgramReminders.leadOptions, id: \.self) { m in
                            Text("\(m) min").tag(m)
                        }
                    }
                    .onChange(of: remindLead) { _ in
                        Task { await alerts.reschedule() }
                    }
                    if alerts.reminders.isEmpty {
                        Text("No tienes avisos programados.").foregroundStyle(.secondary)
                    } else {
                        ForEach(alerts.reminders) { r in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.title).lineLimit(1)
                                Text("\(r.channelName) · \(r.start.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .swipeActions {
                                Button(role: .destructive) {
                                    alerts.remove(channelKey: r.channelKey, start: r.start)
                                } label: {
                                    Label("Quitar", systemImage: "bell.slash")
                                }
                            }
                        }
                    }
                } header: {
                    Text("Avisos de programas")
                } footer: {
                    Text("Desde la guía (Directo) puedes avisarte antes de que empiece un programa; al tocar el aviso se abre el canal. iOS admite hasta 64 avisos a la vez en total.")
                }
                Section {
                    Toggle("Descargar solo con Wi-Fi", isOn: $wifiOnly)
                        .onChange(of: wifiOnly) { _ in Downloads.shared.networkPolicyChanged() }
                    Toggle("Borrar lo ya visto", isOn: $autoDelete)
                        .onChange(of: autoDelete) { on in
                            // al activarlo borra ya las descargas vistas: primero se pregunta
                            if on, Downloads.shared.items.contains(where: session.isWatched(download:)) {
                                confirmAutoDelete = true
                            }
                        }
                } header: {
                    Text("Descargas")
                } footer: {
                    Text("Con \"solo Wi-Fi\" no se gastan datos móviles: la descarga espera a que haya Wi-Fi. \"Borrar lo ya visto\" libera espacio en cuanto terminas una peli o un capítulo descargado.")
                }
                Section {
                    if let t = theme.current {
                        LabeledContent("Tema de temporada", value: "\(t.emoji) \(t.name)")
                    }
                    Toggle("Decoración de temporada", isOn: $decor)
                } header: {
                    Text("Apariencia")
                } footer: {
                    Text("Carraca se viste para Navidad, Halloween, Carnaval y cada estación: color, nieve u hojas cayendo y una fila especial de pelis. Quita la decoración si prefieres la pantalla limpia.")
                }
                Section {
                    Button("Recargar listas de canales y películas") {
                        DiskCache.clear()
                        session.reloadToken += 1
                        dismiss()
                    }
                } footer: {
                    Text("Las listas se guardan 12 horas para que la app vaya rápida.")
                }
                Section {
                    Toggle("Enviar datos de uso anónimos", isOn: $telemetryOn)
                        .onChange(of: telemetryOn) { on in
                            // al apagarlo: se borra lo pendiente y se cambia el identificador anónimo
                            if !on { Telemetry.shared.disable() }
                        }
                } footer: {
                    Text("Ayuda a mejorar la reproducción: errores, cortes y tiempos. No incluye usuario, contraseña, direcciones ni lo que ves.")
                }
                Section {
                    Button("Cerrar sesión", role: .destructive) { confirmLogout = true }
                }
                Section {
                    LabeledContent("Versión", value: "\(AppConfig.version) (\(AppConfig.build))")
                    Link("Política de privacidad", destination: URL(string: AppConfig.panel + "/ios/privacidad.html")!)
                } footer: {
                    Text("Carraca es un reproductor: no incluye ni vende contenido. Tus datos de acceso se guardan solo en este dispositivo.")
                }
            }
            .manageSubscriptionsSheet(isPresented: $manage)
            .confirmationDialog("¿Borrar las descargas ya vistas?", isPresented: $confirmAutoDelete, titleVisibility: .visible) {
                Button("Borrar", role: .destructive) {
                    Downloads.shared.removeWatched(session.isWatched(download:))
                }
                Button("Cancelar", role: .cancel) { autoDelete = false }
            } message: {
                Text("Se borrarán del iPhone las descargas que ya has visto. No se puede deshacer.")
            }
            .confirmationDialog("¿Cerrar sesión?", isPresented: $confirmLogout, titleVisibility: .visible) {
                Button("Cerrar sesión", role: .destructive) {
                    session.logout()
                    dismiss()
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se borrarán también las descargas guardadas en este iPhone.")
            }
            .seasonTint()
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Cerrar") { dismiss() } }
            }
        }
    }
}
