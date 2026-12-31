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
            controller.camPitch = max(0.10, min(1.18, controller.camPitch + dy * 0.006))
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
            if store.showRealMapSatellite {
                HybridMapView(missions: store.visibleMissions, activeMissionId: store.activeMissionId, isCompactMinimap: false)
                    .ignoresSafeArea()
            } else {
                SceneKitViewport(controller: controller, store: store)
                    .ignoresSafeArea()
            }

            // HUD NATIVO GTA V + LOS SIMS + VUELO
            VStack {
                HStack(alignment: .top, spacing: 8) {
                    // Controles superiores compactos y deslizable si pantalla estrecha
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            Button("📱 Menú") { showPhone = true }
                                .buttonStyle(GTAPillStyle())
                            Button(SectorBookmark.all[store.currentSectorIndex % SectorBookmark.all.count].nombre) {
                                store.currentSectorIndex = (store.currentSectorIndex + 1) % SectorBookmark.all.count
                                let s = SectorBookmark.all[store.currentSectorIndex]
                                controller.teleport(x: s.x, z: s.z)
                            }
                            .buttonStyle(GTAPillStyle())
                            Button("🚁 Heli") {
                                store.showRealMapSatellite = false
                                controller.callAndBoard(.helicopter)
                            }
                            .buttonStyle(GTAPillStyle())
                            Button("🛸 Drone") {
                                store.showRealMapSatellite = false
                                controller.callAndBoard(.giantDrone)
                            }
                            .buttonStyle(GTAPillStyle())
                            Button(store.showRealMapSatellite ? "🏙️ 3D" : "🛰️ Satélite") {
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
                    }

                    // Caja GTA + Necesidades Los Sims
                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(store.formatCLP(store.cashCLP))
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundStyle(Color(red: 0.42, green: 0.90, blue: 0.60))
                            Text("NV \(store.levelInfo.level)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color(red: 0.92, green: 0.73, blue: 0.36))
                                .foregroundStyle(.black)
                                .clipShape(Capsule())
                        }
                        HStack(spacing: 6) {
                            Text(store.avatar.nombre).font(.caption2).foregroundStyle(.secondary)
                            Text(store.needs.moodLabel)
                                .font(.caption2.bold())
                                .foregroundStyle(store.needs.plumbobState == 2 ? Color.green : (store.needs.plumbobState == 1 ? Color.yellow : Color.red))
                        }
                        HStack(spacing: 6) {
                            NeedMiniBar(icon: "⚡", value: store.needs.energia)
                            NeedMiniBar(icon: "🍔", value: store.needs.hambre)
                            NeedMiniBar(icon: "🎉", value: store.needs.diversion)
                            NeedMiniBar(icon: "💬", value: store.needs.social)
                        }
                        HStack(spacing: 6) {
                            Text(store.currentZone)
                                .font(.caption2.bold())
                                .foregroundStyle(Color(red: 1.0, green: 0.86, blue: 0.56))
                            if store.altitudeMeters > 0 {
                                Text("\(store.altitudeMeters)m")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.cyan)
                            }
                        }
                    }
                    .padding(8)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal, 12).padding(.top, 8)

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

                if let banner = store.bannerText {
                    VStack(spacing: 4) {
                        Text(banner.title)
                            .font(.system(size: 30, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 1.0, green: 0.86, blue: 0.55))
                        Text(banner.subtitle)
                            .font(.subheadline.bold())
                            .foregroundStyle(Color(red: 0.45, green: 0.95, blue: 0.65))
                    }
                    .padding(.horizontal, 26).padding(.vertical, 12)
                    .background(Color.black.opacity(0.86), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.yellow, lineWidth: 2))
                }

                // Fila inferior: Joystick + Minimapa Satelital Real + Botones + Controles de Altura
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        if !store.showRealMapSatellite {
                            ZStack {
                                Circle().fill(.ultraThinMaterial).frame(width: 92, height: 92)
                                Circle()
                                    .fill(Color(red: 0.92, green: 0.73, blue: 0.36))
                                    .frame(width: 38, height: 38)
                                    .offset(joyOffset)
                            }
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { val in
                                        let maxR: CGFloat = 30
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

                        HybridMapView(missions: store.visibleMissions, activeMissionId: store.activeMissionId, isCompactMinimap: true)
                            .frame(width: 148, height: 96)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(red: 0.92, green: 0.73, blue: 0.36), lineWidth: 2))
                    }

                    Spacer()

                    VStack(spacing: 7) {
                        HStack(spacing: 8) {
                            if store.vehicleMode != .onFoot {
                                Button(store.vehicleMode.isAircraft ? "🛬 Aterrizar" : "🚪 Bajar") {
                                    controller.exitVehicle()
                                }
                                .buttonStyle(GTAActionStyle(isPrimary: false))
                            } else if let near = store.nearVehicleKind {
                                Button("Subir a \(near.displayName)") {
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
                                .font(.caption2.bold())
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }

                    Spacer()

                    // Controles de altitud (en vuelo) + Velocímetro + Turbo
                    VStack(spacing: 7) {
                        if store.vehicleMode.isAircraft {
                            HoldAltitudeButton(label: "▲ SUBIR", onPress: { controller.climbInput = 1 }, onRelease: { controller.climbInput = 0 })
                            HoldAltitudeButton(label: "▼ BAJAR", onPress: { controller.climbInput = -1 }, onRelease: { controller.climbInput = 0 })
                        }
                        if store.vehicleMode != .onFoot {
                            VStack(spacing: 1) {
                                Text("\(store.speedKmh)")
                                    .font(.system(size: 24, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(red: 0.20, green: 0.85, blue: 0.88))
                                Text(store.vehicleMode.isAircraft ? "KM/H · \(store.altitudeMeters)m" : "KM/H")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                        }
                        Button(boostOn ? "⚡ Turbo ON" : "⚡ Turbo") {
                            boostOn.toggle()
                            controller.boostActive = boostOn
                        }
                        .buttonStyle(GTAPillStyle())
                    }
                }
                .padding(.horizontal, 12).padding(.bottom, 10)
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
            Button("💬 Charlar estilo Los Sims (+Social)") {
                store.socialChatWithActiveNPC()
                controller.syncStateFromStore()
            }
            Button("Cerrar", role: .cancel) {}
        } message: {
            Text(store.activeStep?.story ?? "Dirígete al siguiente punto GPS.")
        }
    }
}

struct NeedMiniBar: View {
    let icon: String
    let value: Double

    var barColor: Color {
        if value > 60 { return .green }
        if value > 30 { return .yellow }
        return .red
    }

    var body: some View {
        VStack(spacing: 2) {
            Text(icon).font(.system(size: 10))
            ProgressView(value: max(0, min(100, value)), total: 100)
                .tint(barColor)
                .frame(width: 30)
        }
    }
}

struct HoldAltitudeButton: View {
    let label: String
    let onPress: () -> Void
    let onRelease: () -> Void
    @State private var pressed = false

    var body: some View {
        Text(label)
            .font(.caption2.bold())
            .foregroundStyle(.cyan)
            .frame(width: 68, height: 38)
            .background(pressed ? Color.cyan.opacity(0.32) : Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.cyan, lineWidth: 1.5))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !pressed { pressed = true; onPress() }
                    }
                    .onEnded { _ in
                        pressed = false; onRelease()
                    }
            )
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
                    Text("Personajes").tag(0)
                    Text("Vida Sims").tag(1)
                    Text("Misiones").tag(2)
                    Text("Sectores").tag(3)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if tab == 0 {
                    Form {
                        Section("Elige tu Personaje 3D (Proporciones Realistas)") {
                            ForEach(CharacterPreset.all) { preset in
                                Button {
                                    store.applyPreset(preset)
                                    controller.rebuildAvatar(config: store.avatar)
                                    controller.syncStateFromStore()
                                } label: {
                                    HStack {
                                        Text(preset.emoji).font(.title3)
                                        VStack(alignment: .leading) {
                                            Text(preset.nombre).font(.headline)
                                            Text(preset.rol).font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        if store.avatar.presetId == preset.id {
                                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.yellow)
                                        }
                                    }
                                }
                            }
                        }
                        Section("Personalizar") {
                            TextField("Nombre", text: $store.avatar.nombre)
                            Picker("Accesorio", selection: $store.avatar.sombrero) {
                                ForEach(HeadgearStyle.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                            }
                            Button("Aplicar cambios al personaje 3D") {
                                controller.rebuildAvatar(config: store.avatar)
                                store.saveToDisk()
                                dismiss()
                            }
                        }
                    }
                } else if tab == 1 {
                    Form {
                        Section("Estado de Ánimo: \(store.needs.moodLabel)") {
                            HStack { Text("⚡ Energía"); Spacer(); Text("\(Int(store.needs.energia))%") }
                            HStack { Text("🍔 Hambre"); Spacer(); Text("\(Int(store.needs.hambre))%") }
                            HStack { Text("🎉 Diversión"); Spacer(); Text("\(Int(store.needs.diversion))%") }
                            HStack { Text("💬 Social"); Spacer(); Text("\(Int(store.needs.social))%") }
                            Button("🛏️ Descansar en Depto Av. del Mar (+100% Energía)") {
                                store.restAtApartment()
                                controller.syncStateFromStore()
                            }
                            Button("🍔 Pedir Empanadas ($4.500 CLP)") {
                                _ = store.orderEmpanadas()
                                controller.syncStateFromStore()
                            }
                        }
                        Section("Mejoras de tu Depto Costero") {
                            Button(store.homeUpgrades.camaKing ? "✓ Cama King Vista al Mar" : "Comprar Cama King ($45.000)") {
                                if !store.homeUpgrades.camaKing && store.cashCLP >= 45_000 {
                                    store.cashCLP -= 45_000; store.homeUpgrades.camaKing = true; store.saveToDisk()
                                }
                            }
                            Button(store.homeUpgrades.helipuertoPrivado ? "✓ Helipuerto en Azotea" : "Comprar Helipuerto Privado ($95.000)") {
                                if !store.homeUpgrades.helipuertoPrivado && store.cashCLP >= 95_000 {
                                    store.cashCLP -= 95_000; store.homeUpgrades.helipuertoPrivado = true; store.saveToDisk()
                                }
                            }
                        }
                        Section("Amistades en La Serena & Coquimbo") {
                            ForEach(store.friendships.sorted(by: { $0.key < $1.key }), id: \.key) { name, val in
                                HStack { Text(name); Spacer(); Text("\(val)%").foregroundStyle(.green) }
                            }
                        }
                    }
                } else if tab == 2 {
                    List(store.visibleMissions) { m in
                        Button {
                            store.activeMissionId = m.id
                            store.activeStepIndex = 0
                            if let st = m.steps.first { controller.teleport(x: st.x, z: st.z + 4) }
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("\(m.icono) \(m.titulo)").font(.headline)
                                    Text(m.ciudad).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(store.completedMissionIds.contains(m.id) ? "✓ Lista" : store.formatCLP(m.cashCLP))
                                    .font(.caption.bold())
                                    .foregroundStyle(.yellow)
                            }
                        }
                    }
                } else {
                    Form {
                        Section("Viaje Rápido por Barrios") {
                            ForEach(SectorBookmark.all) { s in
                                Button(s.nombre) {
                                    controller.teleport(x: s.x, z: s.z)
                                    dismiss()
                                }
                            }
                        }
                        Section("Flota Aérea y Costera") {
                            Button("🚁 Despegar en Helicóptero Elqui Air") {
                                controller.callAndBoard(.helicopter); dismiss()
                            }
                            Button("🛸 Despegar en Drone Gigante Sky-Quad") {
                                controller.callAndBoard(.giantDrone); dismiss()
                            }
                            Button("🚗 Conducir Deportivo Costero") {
                                controller.callAndBoard(.car); dismiss()
                            }
                        }
                        Section("Editor 3D y Respaldo UE5") {
                            Toggle("Expansión Valle del Elqui", isOn: $store.elquiActivo)
                            Button("+ Colocar Casa Colonial al tocar mapa") {
                                store.activePlacementKind = "colonial"; dismiss()
                            }
                            Button("+ Colocar Torre Av. del Mar al tocar mapa") {
                                store.activePlacementKind = "tower"; dismiss()
                            }
                            ShareLink(item: store.exportJSONString()) {
                                Label("Exportar mundo en JSON", systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                }
            }
            .navigationTitle("SerenaLife 3D")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cerrar") { dismiss() } } }
        }
    }
}

struct GTAPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.bold())
            .padding(.horizontal, 10).padding(.vertical, 7)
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
            .padding(.horizontal, 16).padding(.vertical, 9)
            .background(isPrimary ? Color(red: 0.92, green: 0.73, blue: 0.36) : Color(red: 0.20, green: 0.80, blue: 0.82), in: Capsule())
            .foregroundStyle(.black)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}
