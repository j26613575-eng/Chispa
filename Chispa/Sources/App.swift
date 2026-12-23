import SwiftUI
import MapKit
import CoreLocation
import CoreMotion

extension Color {
    static let uva = Color(red: 0.36, green: 0.22, blue: 0.93)
    static let chicle = Color(red: 1.0, green: 0.36, blue: 0.62)
    static let lima = Color(red: 0.78, green: 0.96, blue: 0.30)
}

@main
struct ChispaApp: App {
    var body: some Scene { WindowGroup { MapaView() } }
}

struct Amigo: Identifiable {
    let id = UUID()
    let nombre, emoji, estado: String
    let color: Color
    let dLat, dLon: Double
    var bateria: Int
}

final class Ubicacion: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var coord = CLLocationCoordinate2D(latitude: 41.3874, longitude: 2.1686)
    private let manager = CLLocationManager()
    override init() {
        super.init()
        manager.delegate = self
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        if let c = l.last?.coordinate { coord = c }
    }
}

struct Avatar: View {
    let emoji: String
    let color: Color
    var size: CGFloat = 52
    @State private var pulso = false
    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.35))
                .frame(width: size, height: size)
                .scaleEffect(pulso ? 1.7 : 1)
                .opacity(pulso ? 0 : 1)
            Circle().fill(color.gradient).frame(width: size, height: size)
                .overlay(Circle().stroke(.white, lineWidth: 3))
            Text(emoji).font(.system(size: size * 0.55))
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) { pulso = true }
        }
    }
}

struct MapaView: View {
    @StateObject private var ubi = Ubicacion()
    @State private var camara: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var elegido: Amigo?
    @State private var chispazo = false
    @State private var fantasma = false
    private let motion = CMMotionManager()

    private let amigos = [
        Amigo(nombre: "Lucía", emoji: "🦊", estado: "Tomando un café", color: .chicle, dLat: 0.004, dLon: 0.003, bateria: 82),
        Amigo(nombre: "Marc", emoji: "🐸", estado: "En el gimnasio", color: .green, dLat: -0.003, dLon: 0.005, bateria: 41),
        Amigo(nombre: "Noa", emoji: "🐼", estado: "En casa", color: .orange, dLat: 0.002, dLon: -0.006, bateria: 15)
    ]

    private func posicion(_ a: Amigo) -> CLLocationCoordinate2D {
        .init(latitude: ubi.coord.latitude + a.dLat, longitude: ubi.coord.longitude + a.dLon)
    }

    var body: some View {
        ZStack {
            Map(position: $camara) {
                UserAnnotation()
                ForEach(amigos) { a in
                    Annotation(a.nombre, coordinate: posicion(a)) {
                        Avatar(emoji: a.emoji, color: a.color)
                            .onTapGesture { ir(a) }
                    }
                }
            }
            .ignoresSafeArea()

            VStack {
                HStack {
                    Label("Chispa", systemImage: "sparkles")
                        .font(.system(.title, design: .rounded).weight(.heavy))
                        .foregroundStyle(Color.uva)
                        .padding(.horizontal, 18).padding(.vertical, 10)
                        .background(.regularMaterial, in: Capsule())
                    Spacer()
                    Button { withAnimation(.bouncy) { fantasma.toggle() } } label: {
                        Text(fantasma ? "👻" : "👀").font(.title)
                            .padding(10).background(.regularMaterial, in: Circle())
                    }
                    .accessibilityLabel("Modo fantasma")
                }
                if fantasma {
                    Text("Modo fantasma activado")
                        .font(.footnote.bold()).padding(8)
                        .background(Color.lima, in: Capsule()).foregroundStyle(.black)
                }
                Spacer()
                panel
            }
            .padding()

            if chispazo { Fiesta().allowsHitTesting(false) }
        }
        .fontDesign(.rounded)
        .sensoryFeedback(.success, trigger: chispazo) { _, nuevo in nuevo }
        .onAppear(perform: escucharChoque)
    }

    private var panel: some View {
        VStack(spacing: 14) {
            if let a = elegido {
                Text("\(a.nombre): \(a.estado) · 🔋\(a.bateria)%").font(.headline)
            }
            HStack(spacing: 22) {
                ForEach(amigos) { a in
                    Button { ir(a) } label: {
                        VStack {
                            Avatar(emoji: a.emoji, color: a.color, size: 56)
                            Text(a.nombre).font(.caption.bold())
                        }
                    }.buttonStyle(.plain)
                }
            }
            Button(action: chocar) {
                Label("¡Chocar!", systemImage: "bolt.fill")
                    .font(.title3.bold()).frame(maxWidth: .infinity).padding()
                    .background(LinearGradient(colors: [.uva, .chicle], startPoint: .leading, endPoint: .trailing), in: Capsule())
                    .foregroundStyle(.white)
            }
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 32))
    }

    private func ir(_ a: Amigo) {
        withAnimation(.smooth(duration: 1)) {
            elegido = a
            camara = .region(.init(center: posicion(a), latitudinalMeters: 500, longitudinalMeters: 500))
        }
    }

    private func chocar() {
        guard !chispazo else { return }
        chispazo = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { chispazo = false }
    }

    private func escucharChoque() {
        guard motion.isAccelerometerAvailable, !motion.isAccelerometerActive else { return }
        motion.accelerometerUpdateInterval = 0.1
        motion.startAccelerometerUpdates(to: .main) { datos, _ in
            guard let v = datos?.acceleration else { return }
            if (v.x * v.x + v.y * v.y + v.z * v.z).squareRoot() > 2.5 { chocar() }
        }
    }
}

struct Fiesta: View {
    @State private var estalla = false
    var body: some View {
        ZStack {
            Color.uva.opacity(0.45).ignoresSafeArea()
            ForEach(0..<28, id: \.self) { i in
                let angulo = Double(i) / 28 * 2 * .pi
                let radio: Double = i.isMultiple(of: 2) ? 190 : 120
                Text(["✨", "⚡️", "💜", "🎉"][i % 4]).font(.largeTitle)
                    .offset(x: estalla ? cos(angulo) * radio : 0, y: estalla ? sin(angulo) * radio : 0)
                    .opacity(estalla ? 0 : 1)
            }
            Text("¡CHISPA!")
                .font(.system(size: 56, weight: .black, design: .rounded))
                .foregroundStyle(Color.lima)
                .scaleEffect(estalla ? 1 : 0.2)
        }
        .onAppear { withAnimation(.spring(duration: 1.8, bounce: 0.4)) { estalla = true } }
    }
}
