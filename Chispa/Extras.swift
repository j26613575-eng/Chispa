import SwiftUI
import CoreLocation

// MARK: - Distancia y dirección

func metros(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
    let origen = CLLocation(latitude: a.latitude, longitude: a.longitude)
    let destino = CLLocation(latitude: b.latitude, longitude: b.longitude)
    return origen.distance(from: destino)
}

func rumbo(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
    let norte = b.latitude - a.latitude
    let escala = cos(a.latitude * .pi / 180)
    let este = (b.longitude - a.longitude) * escala
    return atan2(este, norte)
}

func textoDistancia(_ d: Double) -> String {
    if d < 50 {
        return "¡Aquí al lado!"
    }
    if d < 1000 {
        return "a \(Int(d)) m"
    }
    return "a \(String(format: "%.1f", d / 1000)) km"
}

// MARK: - Bienvenida

struct Pagina: Identifiable {
    let id: Int
    let emoji: String
    let titulo: String
    let texto: String
}

let paginas = [
    Pagina(
        id: 0,
        emoji: "🗺️",
        titulo: "Tu gente en el mapa",
        texto: "Mira dónde están tus amigos cuando tienen Chispa abierta."
    ),
    Pagina(
        id: 1,
        emoji: "💬",
        titulo: "Habla al momento",
        texto: "Toca una burbuja y escribe, o manda un chispazo."
    ),
    Pagina(
        id: 2,
        emoji: "👻",
        titulo: "Tú decides",
        texto: "Activa el modo fantasma para dejar de compartir tu posición."
    )
]

struct Bienvenida: View {
    @Environment(\.dismiss) private var cerrar
    @State private var actual = 0
    @State private var flota = false

    var body: some View {
        ZStack {
            tinta.ignoresSafeArea()
            VStack(spacing: 24) {
                TabView(selection: $actual) {
                    ForEach(paginas) { pagina in
                        vista(pagina)
                            .tag(pagina.id)
                    }
                }
                .tabViewStyle(.page)

                Button {
                    avanzar()
                } label: {
                    Text(actual == paginas.count - 1 ? "Empezar" : "Siguiente")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(limon, in: Capsule())
                        .foregroundStyle(tinta)
                }
                .padding(.horizontal, 30)
                .padding(.bottom)
            }
        }
        .onAppear {
            flota = true
        }
    }

    private func vista(_ pagina: Pagina) -> some View {
        VStack(spacing: 20) {
            Text(pagina.emoji)
                .font(.system(size: 110))
                .rotationEffect(.degrees(flota ? 8 : -8))
                .offset(y: flota ? -14 : 14)
                .animation(
                    .easeInOut(duration: 1.4).repeatForever(),
                    value: flota
                )
            Text(pagina.titulo)
                .font(.system(.largeTitle, design: .rounded).bold())
            Text(pagina.texto)
                .font(.title3)
                .padding(.horizontal, 30)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.white)
    }

    private func avanzar() {
        if actual < paginas.count - 1 {
            withAnimation(.spring) {
                actual += 1
            }
        } else {
            cerrar()
        }
    }
}

// MARK: - Radar

struct Radar: View {
    @ObservedObject var m: Modelo
    @State private var giro = false
    @State private var elegido: Amigo?

    private let lado: CGFloat = 320

    var body: some View {
        ZStack {
            tinta.ignoresSafeArea()
            VStack(spacing: 30) {
                Text("Radar")
                    .font(.system(.largeTitle, design: .rounded).bold())
                pantalla
                detalle
                Spacer()
            }
            .padding(.top, 30)
            .foregroundStyle(.white)
        }
        .onAppear {
            giro = true
        }
    }

    private var pantalla: some View {
        ZStack {
            ForEach(1...4, id: \.self) { anillo in
                Circle()
                    .stroke(limon.opacity(0.3), lineWidth: 1)
                    .frame(
                        width: lado * CGFloat(anillo) / 4,
                        height: lado * CGFloat(anillo) / 4
                    )
            }
            barrido
            Text("📍")
                .font(.title)
            ForEach(m.amigos) { amigo in
                punto(amigo)
            }
        }
        .frame(width: lado, height: lado)
    }

    private var barrido: some View {
        Circle()
            .fill(
                AngularGradient(
                    colors: [.clear, .clear, limon.opacity(0.5)],
                    center: .center
                )
            )
            .rotationEffect(.degrees(giro ? 360 : 0))
            .animation(
                .linear(duration: 3).repeatForever(autoreverses: false),
                value: giro
            )
    }

    @ViewBuilder
    private func punto(_ amigo: Amigo) -> some View {
        if let yo = m.yo {
            let distancia = metros(yo, amigo.punto)
            let angulo = rumbo(yo, amigo.punto)
            let radio = min(1, log10(1 + distancia / 50) / 3) * Double(lado / 2 - 20)
            Button {
                withAnimation(.spring(bounce: 0.5)) {
                    elegido = amigo
                }
            } label: {
                Text(amigo.emoji)
                    .font(.system(size: elegido?.id == amigo.id ? 44 : 30))
            }
            .offset(
                x: CGFloat(sin(angulo) * radio),
                y: CGFloat(-cos(angulo) * radio)
            )
            .accessibilityLabel(amigo.nombre)
        }
    }

    @ViewBuilder
    private var detalle: some View {
        if let amigo = elegido, let yo = m.yo {
            VStack(spacing: 6) {
                Text(amigo.nombre)
                    .font(.title.bold())
                Text(textoDistancia(metros(yo, amigo.punto)))
                    .foregroundStyle(limon)
                Text(amigo.estado)
            }
            .transition(.scale.combined(with: .opacity))
        } else {
            Text("Toca a un amigo para ver a qué distancia está")
        }
    }
}

// MARK: - Logros

struct Logro: Identifiable {
    let id: String
    let emoji: String
    let meta: Int
    let actual: Int

    var progreso: Double {
        min(1, Double(actual) / Double(meta))
    }

    var conseguido: Bool {
        actual >= meta
    }
}

struct Logros: View {
    let amigos: Int
    @AppStorage("chispazos") private var chispazos = 0
    @State private var aparece = false

    private var lista: [Logro] {
        [
            Logro(id: "Primer amigo", emoji: "🤝", meta: 1, actual: amigos),
            Logro(id: "Pandilla", emoji: "🎉", meta: 5, actual: amigos),
            Logro(id: "Primera chispa", emoji: "⚡️", meta: 1, actual: chispazos),
            Logro(id: "Electricista", emoji: "🔌", meta: 25, actual: chispazos),
            Logro(id: "Tormenta", emoji: "🌩️", meta: 100, actual: chispazos)
        ]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("Tus logros")
                    .font(.system(.largeTitle, design: .rounded).bold())
                ForEach(Array(lista.enumerated()), id: \.element.id) { indice, logro in
                    fila(logro)
                        .offset(x: aparece ? 0 : 400)
                        .animation(
                            .spring(bounce: 0.4).delay(Double(indice) * 0.1),
                            value: aparece
                        )
                }
            }
            .padding()
        }
        .foregroundStyle(.white)
        .background(tinta)
        .onAppear {
            aparece = true
        }
    }

    private func fila(_ logro: Logro) -> some View {
        HStack(spacing: 16) {
            Text(logro.emoji)
                .font(.system(size: 44))
                .grayscale(logro.conseguido ? 0 : 1)
            VStack(alignment: .leading, spacing: 8) {
                Text(logro.id)
                    .font(.headline)
                ProgressView(value: logro.progreso)
                    .tint(logro.conseguido ? limon : fresa)
                Text("\(min(logro.actual, logro.meta)) de \(logro.meta)")
                    .font(.caption)
            }
        }
        .padding()
        .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 22))
    }
}

// MARK: - Respuestas rápidas

struct Rapidas: View {
    let mandar: (String) -> Void

    private let frases = [
        "👋 ¡Hola!",
        "📍 ¿Dónde estás?",
        "🏃 Voy para allá",
        "⏰ Llego en 5",
        "🍕 ¿Comemos?",
        "❤️"
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(frases, id: \.self) { frase in
                    Button(frase) {
                        mandar(frase)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.15), in: Capsule())
                }
            }
            .padding(.horizontal)
        }
    }
}

// MARK: - Estados rápidos

struct SelectorEstado: View {
    @Binding var estado: String

    private let opciones = [
        "¡Libre! 🙌",
        "Estudiando 📚",
        "Trabajando 💻",
        "En el gym 💪",
        "Comiendo 🍕",
        "De fiesta 🥳",
        "Durmiendo 😴"
    ]

    private let columnas = [
        GridItem(.adaptive(minimum: 130))
    ]

    var body: some View {
        LazyVGrid(columns: columnas, spacing: 8) {
            ForEach(opciones, id: \.self) { opcion in
                boton(opcion)
            }
        }
    }

    private func boton(_ opcion: String) -> some View {
        let activo = estado == opcion
        return Button {
            withAnimation(.spring(bounce: 0.5)) {
                estado = opcion
            }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            Text(opcion)
                .font(.subheadline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    activo ? limon : Color.gray.opacity(0.2),
                    in: Capsule()
                )
                .foregroundStyle(activo ? tinta : Color.primary)
                .scaleEffect(activo ? 1.05 : 1)
        }
        .buttonStyle(.plain)
    }
}
