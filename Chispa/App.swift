import SwiftUI
import MapKit
import CoreLocation

let tinta = Color(red: 0.13, green: 0.10, blue: 0.32)
let limon = Color(red: 1.00, green: 0.85, blue: 0.24)
let fresa = Color(red: 1.00, green: 0.36, blue: 0.54)

struct Amigo: Codable, Identifiable {
    var id: String
    var nombre: String
    var emoji: String
    var estado: String
    var lat: Double
    var lon: Double
    var bateria: Int
    var visto: Double
    var punto: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
}

struct Mensaje: Codable, Identifiable {
    var id: String
    var de: String
    var texto: String
    var fecha: Double
}

@MainActor
final class Modelo: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    @Published var amigos: [Amigo] = []
    @Published var mensajes: [String: [Mensaje]] = [:]
    @Published var yo: CLLocationCoordinate2D?
    @Published var error: String?
    @Published var codigos = UserDefaults.standard.stringArray(forKey: "amigos") ?? [] {
        didSet { UserDefaults.standard.set(codigos, forKey: "amigos") }
    }
    private let gps = CLLocationManager()
    let id: String = {
        if let v = UserDefaults.standard.string(forKey: "id") { return v }
        let v = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        UserDefaults.standard.set(v, forKey: "id")
        return v
    }()
    var url: String { (UserDefaults.standard.string(forKey: "url") ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/ ")) }

    override init() {
        super.init()
        UIDevice.current.isBatteryMonitoringEnabled = true
        gps.delegate = self
        gps.requestWhenInUseAuthorization()
        gps.startUpdatingLocation()
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) { yo = l.last?.coordinate }

    private func pedir(_ ruta: String, _ metodo: String = "GET", _ cuerpo: Data? = nil) async throws -> Data {
        guard let u = URL(string: "\(url)/rooms/\(ruta).json") else { throw URLError(.badURL) }
        var r = URLRequest(url: u)
        r.httpMethod = metodo
        r.httpBody = cuerpo
        let (d, res) = try await URLSession.shared.data(for: r)
        guard (res as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return d
    }

    func sala(_ otro: String) -> String { [id, otro].sorted().joined() }

    func sincronizar(nombre: String, emoji: String, estado: String, fantasma: Bool) async {
        guard let p = yo else { return }
        let ahora = Date().timeIntervalSince1970
        if url.isEmpty {
            let demo = [("Lucía", "🦊", "Tomando algo ☕️", 0.004, 0.003), ("Marco", "🐸", "En el gym 💪", -0.003, 0.005), ("Nora", "🐙", "Estudiando 📚", 0.002, -0.006)]
            amigos = demo.map { Amigo(id: $0.0, nombre: $0.0, emoji: $0.1, estado: $0.2, lat: p.latitude + $0.3, lon: p.longitude + $0.4, bateria: 72, visto: ahora) }
            return
        }
        do {
            if fantasma {
                _ = try await pedir("\(id)/perfil", "DELETE")
            } else {
                let yoAmigo = Amigo(id: id, nombre: nombre, emoji: emoji, estado: estado, lat: p.latitude, lon: p.longitude, bateria: max(0, Int(UIDevice.current.batteryLevel * 100)), visto: ahora)
                _ = try await pedir("\(id)/perfil", "PUT", JSONEncoder().encode(yoAmigo))
            }
            var lista: [Amigo] = []
            for c in codigos {
                let d = try await pedir("\(c)/perfil")
                if let a = try JSONDecoder().decode(Amigo?.self, from: d) { lista.append(a) }
            }
            amigos = lista
            error = nil
        } catch { self.error = "No se puede conectar. Revisa la URL." }
    }

    func agregar(_ codigo: String) {
        let c = codigo.trimmingCharacters(in: .whitespacesAndNewlines)
        if c.count == 32, c.allSatisfy(\.isHexDigit), c != id, !codigos.contains(c) { codigos.append(c) }
    }

    func cargar(_ otro: String) async {
        guard !url.isEmpty, let d = try? await pedir("\(sala(otro))/msgs"),
              let m = try? JSONDecoder().decode([String: Mensaje]?.self, from: d) else { return }
        mensajes[otro] = m.values.sorted { $0.fecha < $1.fecha }
    }

    func enviar(_ texto: String, a otro: String) async {
        let m = Mensaje(id: UUID().uuidString, de: id, texto: texto, fecha: Date().timeIntervalSince1970)
        if url.isEmpty {
            mensajes[otro, default: []].append(m)
            try? await Task.sleep(for: .seconds(1))
            mensajes[otro, default: []].append(Mensaje(id: UUID().uuidString, de: otro, texto: ["jajaja 😂", "voy para allá 🏃", "¿dónde estás?"].randomElement()!, fecha: m.fecha + 1))
            return
        }
        do {
            _ = try await pedir("\(sala(otro))/msgs/\(m.id)", "PUT", JSONEncoder().encode(m))
            await cargar(otro)
        } catch { self.error = "El mensaje no se ha enviado" }
    }
}

struct Burbuja: View {
    let emoji: String
    var color = limon
    @State private var late = false
    var body: some View {
        ZStack {
            Circle().stroke(color, lineWidth: 3)
                .scaleEffect(late ? 1.7 : 1).opacity(late ? 0 : 1)
                .animation(.easeOut(duration: 1.6).repeatForever(autoreverses: false), value: late)
            Circle().fill(color.gradient)
            Text(emoji).font(.system(size: 28))
                .offset(y: late ? -3 : 3)
                .animation(.easeInOut(duration: 1).repeatForever(), value: late)
        }
        .frame(width: 52, height: 52)
        .onAppear { late = true }
    }
}

struct Lluvia: View {
    @State private var sube = false
    var body: some View {
        ZStack {
            ForEach(0..<30, id: \.self) { i in
                Text(["⚡️", "✨", "💛", "💖"][i % 4]).font(.system(size: CGFloat(24 + i % 5 * 8)))
                    .rotationEffect(.degrees(sube ? Double(i * 40) : 0))
                    .offset(x: CGFloat((i * 67) % 340 - 170), y: sube ? -500 - CGFloat(i * 15) : 500)
            }
        }
        .allowsHitTesting(false)
        .onAppear { withAnimation(.easeOut(duration: 1.8)) { sube = true } }
    }
}

struct Chat: View {
    @ObservedObject var m: Modelo
    let amigo: Amigo
    @State private var texto = ""
    @State private var lluvia = false
    private let reloj = Timer.publish(every: 3, on: .main, in: .common).autoconnect()
    var lista: [Mensaje] { m.mensajes[amigo.id] ?? [] }

    var body: some View {
        VStack {
            HStack {
                Burbuja(emoji: amigo.emoji)
                VStack(alignment: .leading) {
                    Text(amigo.nombre).font(.title2.bold())
                    Text(amigo.estado).font(.caption)
                }
                Spacer()
                Button("⚡️") { mandar("⚡️ ¡Chispazo!") }.font(.largeTitle)
            }.padding()
            ScrollViewReader { sp in
                ScrollView {
                    ForEach(lista) { x in
                        let mio = x.de == m.id
                        Text(x.texto)
                            .padding(12)
                            .background(mio ? fresa : limon, in: RoundedRectangle(cornerRadius: 20))
                            .foregroundStyle(mio ? Color.white : tinta)
                            .frame(maxWidth: .infinity, alignment: mio ? .trailing : .leading)
                            .padding(.horizontal)
                            .transition(.scale.combined(with: .opacity))
                            .id(x.id)
                    }
                }
                .animation(.spring(bounce: 0.45), value: lista.count)
                .onChange(of: lista.count) {
                    withAnimation { sp.scrollTo(lista.last?.id) }
                    if lista.last?.texto.hasPrefix("⚡️") == true { chispear() }
                }
            }
            Rapidas { mandar($0) }
            HStack {
                TextField("Escribe algo…", text: $texto).padding(12).background(.white.opacity(0.15), in: Capsule())
                Button { mandar(texto); texto = "" } label: { Image(systemName: "paperplane.circle.fill").font(.largeTitle) }
                    .disabled(texto.isEmpty)
                    .accessibilityLabel("Enviar")
            }.padding()
        }
        .foregroundStyle(.white).tint(limon)
        .background(tinta)
        .overlay { if lluvia { Lluvia() } }
        .task { await m.cargar(amigo.id) }
        .onReceive(reloj) { _ in Task { await m.cargar(amigo.id) } }
    }
    @AppStorage("chispazos") private var chispazos = 0
    func mandar(_ t: String) {
        if t.hasPrefix("⚡️") { chispazos += 1 }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        Task { await m.enviar(t, a: amigo.id) }
    }
    func chispear() {
        lluvia = true
        Task { try? await Task.sleep(for: .seconds(2)); lluvia = false }
    }
}

struct Principal: View {
    @StateObject private var m = Modelo()
    @AppStorage("nombre") private var nombre = ""
    @AppStorage("emoji") private var emoji = "😎"
    @AppStorage("estado") private var estado = "¡Libre! 🙌"
    @AppStorage("url") private var url = ""
    @State private var camara: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var fantasma = false
    @State private var ajustes = false
    @State private var chat: Amigo?
    @State private var nuevo = ""
    @State private var radar = false
    @State private var logros = false
    @State private var intro = false
    @AppStorage("introVista") private var introVista = false
    private let reloj = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack(alignment: .bottom) {
            Map(position: $camara) {
                if let p = m.yo {
                    Annotation("Tú", coordinate: p) { Burbuja(emoji: fantasma ? "👻" : emoji, color: fresa) }
                }
                ForEach(m.amigos) { a in
                    Annotation(a.nombre, coordinate: a.punto) {
                        Button { chat = a } label: { Burbuja(emoji: a.emoji) }
                    }
                }
            }.ignoresSafeArea()
            panel
        }
        .sheet(item: $chat) { a in Chat(m: m, amigo: a) }
        .sheet(isPresented: $ajustes) { hoja }
        .onReceive(reloj) { _ in refrescar() }
        .onChange(of: fantasma) { refrescar() }
        .sheet(isPresented: $radar) { Radar(m: m) }
        .sheet(isPresented: $logros) { Logros(amigos: m.codigos.count) }
        .fullScreenCover(isPresented: $intro, onDismiss: { introVista = true; ajustes = nombre.isEmpty }) { Bienvenida() }
        .onAppear {
            if introVista { ajustes = nombre.isEmpty } else { intro = true }
        }
    }

    var panel: some View {
        VStack(spacing: 14) {
            HStack(spacing: 18) {
                Text("Chispa ⚡️").font(.system(.title, design: .rounded).weight(.black))
                Spacer()
                Button { radar = true } label: { Image(systemName: "dot.radiowaves.left.and.right") }
                    .accessibilityLabel("Radar")
                Button { logros = true } label: { Image(systemName: "trophy.fill") }
                    .accessibilityLabel("Logros")
                Button { ajustes = true } label: { Image(systemName: "person.badge.plus") }
                    .accessibilityLabel("Perfil y amigos")
                Button { withAnimation(.spring) { fantasma.toggle() } } label: { Text(fantasma ? "👻" : "👀") }
                    .accessibilityLabel("Modo fantasma")
                Button { withAnimation(.spring) { camara = .userLocation(fallback: .automatic) } } label: { Image(systemName: "location.fill") }
                    .accessibilityLabel("Centrar en mí")
            }.font(.title2)
            if let e = m.error { Text(e).foregroundStyle(fresa) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 22) {
                    ForEach(m.amigos) { a in
                        VStack {
                            Button {
                                withAnimation(.spring) { camara = .region(.init(center: a.punto, latitudinalMeters: 500, longitudinalMeters: 500)) }
                            } label: { Burbuja(emoji: a.emoji) }
                            Text(a.nombre).bold()
                            Text("🔋\(a.bateria)% \(Date(timeIntervalSince1970: a.visto).formatted(date: .omitted, time: .shortened))").font(.caption2)
                            Button { chat = a } label: { Image(systemName: "bubble.left.fill") }
                                .accessibilityLabel("Escribir a \(a.nombre)")
                        }.transition(.scale)
                    }
                }.padding(10).animation(.spring(bounce: 0.5), value: m.amigos.count)
            }
        }
        .foregroundStyle(.white).padding(18)
        .background(tinta, in: RoundedRectangle(cornerRadius: 32))
        .padding(10)
    }

    var hoja: some View {
        Form {
            Section("Tu perfil") {
                TextField("Tu nombre", text: $nombre)
                TextField("Tu estado", text: $estado)
                SelectorEstado(estado: $estado)
                Picker("Tu icono", selection: $emoji) {
                    ForEach(["😎", "🦊", "🐸", "🐙", "🦄", "🐼", "🔥", "👽"], id: \.self) { Text($0) }
                }
            }
            Section("Añadir amigos (los dos tenéis que añadiros)") {
                ShareLink("Compartir mi código", item: m.id)
                TextField("Código de tu amigo", text: $nuevo).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Añadir amigo") { m.agregar(nuevo); nuevo = ""; refrescar() }
            }
            Section("Amigos (desliza para quitar)") {
                ForEach(m.codigos, id: \.self) { c in
                    Text(m.amigos.first { $0.id == c }?.nombre ?? String(c.prefix(8)))
                }.onDelete { m.codigos.remove(atOffsets: $0); refrescar() }
            }
            Section("Servidor (vacío = modo demo)") {
                TextField("URL de Firebase", text: $url).textInputAutocapitalization(.never).autocorrectionDisabled()
            }
            Button("Listo") { ajustes = false; refrescar() }.disabled(nombre.isEmpty)
        }
        .interactiveDismissDisabled(nombre.isEmpty)
    }

    func refrescar() {
        Task { await m.sincronizar(nombre: nombre, emoji: emoji, estado: estado, fantasma: fantasma) }
    }
}

@main
struct ChispaApp: App {
    var body: some Scene { WindowGroup { Principal() } }
}
