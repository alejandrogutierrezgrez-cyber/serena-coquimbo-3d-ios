import SwiftUI
import SceneKit

struct SceneKitViewport: UIViewRepresentable {
    let controller: CitySceneController
    @ObservedObject var store: GameWorldStore

    func makeCoordinator() -> Coordinator { Coordinator(controller: controller) }

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView()
        v.scene = controller.scene
        v.pointOfView = controller.cameraNode
        v.delegate = controller
        v.isPlaying = true
        v.preferredFramesPerSecond = 120
        v.antialiasingMode = .multisampling4X
        v.rendersContinuously = true

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleOrbit(_:)))
        v.addGestureRecognizer(pan)

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        v.addGestureRecognizer(tap)
        return v
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    final class Coordinator: NSObject {
        let controller: CitySceneController
        private var lastPt = CGPoint.zero
        init(controller: CitySceneController) { self.controller = controller }

        @objc func handleOrbit(_ g: UIPanGestureRecognizer) {
            let pt = g.location(in: g.view)
            if g.state == .began { lastPt = pt; return }
            let dx = Float(pt.x - lastPt.x), dy = Float(pt.y - lastPt.y)
            controller.camYaw -= dx * 0.008
            controller.camPitch = max(0.14, min(1.15, controller.camPitch + dy * 0.006))
            lastPt = pt
        }

        @objc func handleTap(_ g: UITapGestureRecognizer) {
            guard let v = g.view as? SCNView else { return }
            controller.placePropAtScreenTap(in: v, point: g.location(in: v))
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: GameWorldStore
    @State private var controller = CitySceneController()
    @State private var showPhone = false
    @State private var showBriefing = false
    @State private var boostOn = false
    @State private var joyOffset = CGSize.zero

    var body: some View {
        ZStack {
            // Capa principal: 3D Metal SceneKit o Satélite 3D real Apple MapKit en pantalla completa
            if store.showRealMapSatellite {
                HybridMapView(missions: store.visibleMissions, activeMissionId: store.activeMissionId, isCompactMinimap: false)
                    .ignoresSafeArea()
            } else {
                SceneKitViewport(controller: controller, store: store)
                    .ignoresSafeArea()
            }

            // HUD NATIVO ESTILO GTA V
            VStack {
                // Barra superior
                HStack(alignment: .top) {
                    HStack(spacing: 8) {
                        Button("📱 SerenaPhone") { showPhone = true }
                            .buttonStyle(GTAPillStyle())
                        Button(store.showRealMapSatellite ? "🏙️ Volver a 3D" : "🛰️ Satélite 3D Real") {
                            store.showRealMapSatellite.toggle()
                        }
                        .buttonStyle(GTAPillStyle())
                        Button(store.timeOfDay.rawValue) {
                            let all = TimeOfDayMode.allCases
                            let idx = ((all.firstIndex(of: store.timeOfDay) ?? 0) + 1) % all.count
                            store.timeOfDay = all[idx]
                            controller.applyTimeOfDay(store.timeOfDay)
                        }
                        .buttonStyle(GTAPillStyle())
                    }

                    Spacer()

                    // Caja de Dinero + Nivel estilo GTA V
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(store.formatCLP(store.cashCLP))
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 0.42, green: 0.90, blue: 0.60))
                        HStack(spacing: 6) {
                            Text(store.avatar.nombre).font(.caption).foregroundStyle(.secondary)
                            Text("NV \(store.levelInfo.level)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Color(red: 0.92, green: 0.73, blue: 0.36))
                                .foregroundStyle(.black)
                                .clipShape(Capsule())
                        }
                        ProgressView(value: store.levelInfo.progress)
                            .tint(Color(red: 0.20, green: 0.82, blue: 0.84))
                            .frame(width: 150)
                        Text(store.currentZone)
                            .font(.caption2.bold())
                            .foregroundStyle(Color(red: 1.0, green: 0.86, blue: 0.56))
                    }
                    .padding(10)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal, 14).padding(.top, 10)

                if let kind = store.activePlacementKind {
                    HStack {
                        Text("Toca el suelo 3D para colocar: \(kind)")
                            .font(.caption.bold())
                        Button("Cancelar") { store.activePlacementKind = nil }
                            .font(.caption.bold()).foregroundStyle(.yellow)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                }

                Spacer()

                // Banner "MISIÓN SUPERADA"
                if let banner = store.bannerText {
                    VStack(spacing: 4) {
                        Text(banner.title)
                            .font(.system(size: 32, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 1.0, green: 0.86, blue: 0.55))
                        Text(banner.subtitle)
                            .font(.subheadline.bold())
                            .foregroundStyle(Color(red: 0.45, green: 0.95, blue: 0.65))
                    }
                    .padding(.horizontal, 28).padding(.vertical, 14)
                    .background(Color.black.opacity(0.86), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.yellow, lineWidth: 2))
                }

                // Fila inferior: Minimapa Satelital Real + Joystick + Botones de acción + Velocímetro
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        // Joystick táctil nativo
                        if !store.showRealMapSatellite {
                            ZStack {
                                Circle().fill(.ultraThinMaterial).frame(width: 96, height: 96)
                                Circle()
                                    .fill(Color(red: 0.92, green: 0.73, blue: 0.36))
                                    .frame(width: 40, height: 40)
                                    .offset(joyOffset)
                            }
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { val in
                                        let maxR: CGFloat = 32
                                        let dist = hypot(val.translation.width, val.translation.height)
                                        let clamped = dist > maxR
                                            ? CGSize(width: val.translation.width / dist * maxR, height: val.translation.height / dist * maxR)
                                            : val.translation
                                        joyOffset = clamped
                                        controller.joyInput = CGVector(dx: clamped.width / maxR, dy: clamped.height / maxR)
                                    }
                                    .onEnded { _ in
                                        joyOffset = .zero
                                        controller.joyInput = .zero
                                    }
                            )
                        }

                        // Minimapa Satelital 3D Real de Apple MapKit (estilo GTA V)
                        HybridMapView(missions: store.visibleMissions, activeMissionId: store.activeMissionId, isCompactMinimap: true)
                            .frame(width: 158, height: 104)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(red: 0.92, green: 0.73, blue: 0.36), lineWidth: 2))
                    }

                    Spacer()

                    // Subtítulo de misión activa + botones contextuales
                    VStack(spacing: 8) {
                        HStack(spacing: 10) {
                            if store.isDriving || store.nearVehicleName != nil {
                                Button(store.isDriving ? "🚪 Bajar del Auto" : "🚗 Subir al Auto") {
                                    controller.toggleEnterExitVehicle()
                                }
                                .buttonStyle(GTAActionStyle(isPrimary: false))
                            }
                            if store.canInteractMission, let m = store.activeMission {
                                Button("\(m.icono) Hablar / Misión") { showBriefing = true }
                                    .buttonStyle(GTAActionStyle(isPrimary: true))
                            }
                        }
                        if let m = store.activeMission, let st = store.activeStep {
                            Text("\(m.titulo): \(st.label)")
                                .font(.caption.bold())
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 14).padding(.vertical, 7)
                                .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }

                    Spacer()

                    // Velocímetro / Turbo
                    VStack(spacing: 8) {
                        if store.isDriving {
                            VStack(spacing: 2) {
                                Text("\(store.speedKmh)")
                                    .font(.system(size: 28, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(red: 0.20, green: 0.85, blue: 0.88))
                                Text("KM/H").font(.caption2).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        }
                        Button(boostOn ? "⚡ Turbo ON" : "⚡ Turbo") {
                            boostOn.toggle()
                            controller.boostActive = boostOn
                        }
                        .buttonStyle(GTAPillStyle())
                    }
                }
                .padding(.horizontal, 14).padding(.bottom, 12)
            }
        }
        .onAppear {
            controller.attach(store: store)
            store.requestRealGPS()
        }
        .onChange(of: store.activePlacementKind) { _, _ in controller.syncStateFromStore() }
        .onChange(of: store.activeMissionId) { _, _ in controller.syncStateFromStore() }
        .onChange(of: store.activeStepIndex) { _, _ in controller.syncStateFromStore() }
        .sheet(isPresented: $showPhone) {
            SerenaPhoneSheet(controller: controller)
                .environmentObject(store)
        }
        .alert(store.activeMission?.titulo ?? "Misión", isPresented: $showBriefing) {
            Button("Aceptar / Continuar") {
                store.advanceActiveMission()
                controller.syncStateFromStore()
            }
            Button("Cerrar", role: .cancel) {}
        } message: {
            Text(store.activeStep?.story ?? "Dirígete al siguiente punto GPS.")
        }
    }
}

struct SerenaPhoneSheet: View {
    @EnvironmentObject var store: GameWorldStore
    @Environment(\.dismiss) var dismiss
    let controller: CitySceneController
    @State private var tab = 0

    var body: some View {
        NavigationStack {
            VStack {
                Picker("Sección", selection: $tab) {
                    Text("Misiones").tag(0)
                    Text("Personaje").tag(1)
                    Text("Editor 3D").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if tab == 0 {
                    List(store.visibleMissions) { m in
                        Button {
                            store.activeMissionId = m.id
                            store.activeStepIndex = 0
                            if let st = m.steps.first { controller.teleport(x: st.x, z: st.z + 4) }
                            dismiss()
                        } label: {
                            HStack {
                                Text("\(m.icono) \(m.titulo)")
                                    .font(.headline)
                                Spacer()
                                Text(store.completedMissionIds.contains(m.id) ? "✓ Lista" : store.formatCLP(m.cashCLP))
                                    .font(.caption.bold())
                                    .foregroundStyle(.yellow)
                            }
                        }
                    }
                } else if tab == 1 {
                    Form {
                        TextField("Nombre del personaje", text: $store.avatar.nombre)
                        Picker("Accesorio", selection: $store.avatar.sombrero) {
                            ForEach(HeadgearStyle.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        Button("Aplicar cambios al personaje 3D") {
                            controller.rebuildAvatar(config: store.avatar)
                            store.saveToDisk()
                            dismiss()
                        }
                    }
                } else {
                    Form {
                        Toggle("Expansión Valle del Elqui", isOn: $store.elquiActivo)
                        Section("Integrar edificios al tocar el terreno 3D") {
                            Button("+ Colocar Edificio Colonial") {
                                store.activePlacementKind = "colonial"; dismiss()
                            }
                            Button("+ Colocar Torre Costera Av. del Mar") {
                                store.activePlacementKind = "tower"; dismiss()
                            }
                        }
                        Section("Respaldo y migración a Unreal Engine 5") {
                            ShareLink(item: store.exportJSONString()) {
                                Label("Exportar mundo en JSON", systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                }
            }
            .navigationTitle("SerenaPhone")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cerrar") { dismiss() } } }
        }
    }
}

struct GTAPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.bold())
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color(red: 0.92, green: 0.73, blue: 0.36).opacity(0.6), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
    }
}

struct GTAActionStyle: ButtonStyle {
    let isPrimary: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.bold())
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(isPrimary ? Color(red: 0.92, green: 0.73, blue: 0.36) : Color(red: 0.20, green: 0.80, blue: 0.82), in: Capsule())
            .foregroundStyle(.black)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}
