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
        pan.maximumNumberOfTouches = 1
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
            controller.camPitch = max(0.08, min(1.20, controller.camPitch + dy * 0.006))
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
    @StateObject private var controller = CitySceneController()
    @State private var showPhone = false
    @State private var activeDialogNPC: WorldNPC? = nil
    @State private var boostOn = false
    @GestureState private var joyDragOffset: CGSize = .zero

    var body: some View {
        let obj = store.activeObjectiveTarget

        ZStack {
            if store.showRealMapSatellite {
                HybridMapView(
                    playerX: store.playerX,
                    playerZ: store.playerZ,
                    objectiveX: obj.x,
                    objectiveZ: obj.z,
                    objectiveTitle: obj.title,
                    isCompactMinimap: false
                )
                .ignoresSafeArea()
            } else {
                SceneKitViewport(controller: controller, store: store)
                    .ignoresSafeArea()
            }

            // HUD ULTRA-LIMPIO (Íconos desplazables sin solaparse en Portrait 393/430pt ni Landscape)
            VStack(spacing: 6) {
                HStack(alignment: .top, spacing: 6) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 4) {
                            Button("☰") { showPhone = true }
                                .buttonStyle(GTAIconPillStyle())
                            Button(store.gameMode == .story ? "📖" : "🗺️") {
                                store.toggleGameMode()
                                controller.syncStateFromStore()
                            }
                            .buttonStyle(GTAIconPillStyle())
                            Button("📍") {
                                store.currentSectorIndex = (store.currentSectorIndex + 1) % SectorBookmark.all.count
                                let s = SectorBookmark.all[store.currentSectorIndex]
                                store.showRealMapSatellite = false
                                controller.teleport(x: s.x, z: s.z)
                                store.showBanner(title: s.nombre, subtitle: s.detalle)
                            }
                            .buttonStyle(GTAIconPillStyle())
                            Button("🛩️") {
                                store.showRealMapSatellite = false
                                controller.callAndBoard(.seaplane)
                            }
                            .buttonStyle(GTAIconPillStyle())
                            Button("🚁") {
                                store.showRealMapSatellite = false
                                controller.callAndBoard(.helicopter)
                            }
                            .buttonStyle(GTAIconPillStyle())
                            Button("🛸") {
                                store.showRealMapSatellite = false
                                controller.callAndBoard(.giantDrone)
                            }
                            .buttonStyle(GTAIconPillStyle())
                            Button(store.showRealMapSatellite ? "🏙️" : "🛰️") {
                                store.showRealMapSatellite.toggle()
                            }
                            .buttonStyle(GTAIconPillStyle())
                            Button(store.timeOfDay == .day ? "☀️" : (store.timeOfDay == .sunset ? "🌅" : "🌙")) {
                                let all = TimeOfDayMode.allCases
                                let idx = ((all.firstIndex(of: store.timeOfDay) ?? 0) + 1) % all.count
                                store.timeOfDay = all[idx]
                                controller.applyTimeOfDay(store.timeOfDay)
                                store.saveToDisk()
                            }
                            .buttonStyle(GTAIconPillStyle())
                        }
                    }

                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(spacing: 4) {
                            Text(store.formatCLP(store.cashCLP))
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(Color(red: 0.42, green: 0.90, blue: 0.60))
                                .lineLimit(1)
                            Text("NV\(store.levelInfo.level)")
                                .font(.system(size: 8.5, weight: .heavy))
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Color(red: 0.92, green: 0.73, blue: 0.36))
                                .foregroundStyle(.black)
                                .clipShape(Capsule())
                        }
                        HStack(spacing: 4) {
                            NeedMiniBar(icon: "⚡", value: store.needs.energia)
                            NeedMiniBar(icon: "🍔", value: store.needs.hambre)
                            NeedMiniBar(icon: "🎉", value: store.needs.diversion)
                            NeedMiniBar(icon: "💬", value: store.needs.social)
                        }
                        HStack(spacing: 4) {
                            Text(store.currentZone.components(separatedBy: " · ").first ?? store.currentZone)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Color(red: 1.0, green: 0.86, blue: 0.56))
                                .lineLimit(1)
                            if store.altitudeMeters > 1 {
                                Text("\(store.altitudeMeters)m")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.cyan)
                            }
                        }
                    }
                    .padding(.horizontal, 7).padding(.vertical, 5)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                }
                .padding(.horizontal, 8).padding(.top, 6)

                if let kind = store.activePlacementKind {
                    HStack {
                        Text("Toca suelo 3D: \(kind)")
                            .font(.caption2.bold())
                        Button("✕") { store.activePlacementKind = nil }
                            .font(.caption2.bold()).foregroundStyle(.yellow)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(.ultraThinMaterial, in: Capsule())
                }

                if let banner = store.bannerText {
                    VStack(spacing: 2) {
                        Text(banner.title)
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 1.0, green: 0.86, blue: 0.55))
                        Text(banner.subtitle)
                            .font(.caption2.bold())
                            .foregroundStyle(Color(red: 0.45, green: 0.95, blue: 0.65))
                    }
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(Color.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.yellow.opacity(0.85), lineWidth: 1.2))
                    .allowsHitTesting(false)
                }

                Spacer()

                // Fila inferior compacta: Joystick + Minimapa Satelital 1:1 (ocultos en modo satélite pantalla completa)
                HStack(alignment: .bottom) {
                    if !store.showRealMapSatellite {
                        VStack(alignment: .leading, spacing: 6) {
                            ZStack {
                                Circle().fill(Color.black.opacity(0.32)).frame(width: 78, height: 78)
                                Circle()
                                    .fill(Color(red: 0.92, green: 0.73, blue: 0.36).opacity(0.82))
                                    .frame(width: 30, height: 30)
                                    .offset(joyDragOffset)
                            }
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .updating($joyDragOffset) { val, state, _ in
                                        let maxR: CGFloat = 26
                                        let dist = hypot(val.translation.width, val.translation.height)
                                        state = dist > maxR
                                            ? CGSize(width: val.translation.width / dist * maxR, height: val.translation.height / dist * maxR)
                                            : val.translation
                                    }
                            )
                            .onChange(of: joyDragOffset) { _, newOff in
                                let maxR: CGFloat = 26
                                controller.joyInput = CGVector(dx: newOff.width / maxR, dy: newOff.height / maxR)
                            }

                            HybridMapView(
                                playerX: store.playerX,
                                playerZ: store.playerZ,
                                objectiveX: obj.x,
                                objectiveZ: obj.z,
                                objectiveTitle: obj.title,
                                isCompactMinimap: true
                            )
                            .frame(width: 112, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(red: 0.92, green: 0.73, blue: 0.36).opacity(0.75), lineWidth: 1.5))
                        }
                    }

                    Spacer()

                    VStack(spacing: 5) {
                        HStack(spacing: 6) {
                            if store.vehicleMode != .onFoot {
                                Button(store.vehicleMode.isAircraft ? "🛬 Bajar" : "🚪 Bajar") {
                                    controller.exitVehicle()
                                }
                                .buttonStyle(GTAActionStyle(isPrimary: false))
                            } else if let near = store.nearVehicleKind {
                                Button("Subir \(near.isAircraft ? "🛩️" : "🚗")") {
                                    controller.toggleEnterExitVehicle()
                                }
                                .buttonStyle(GTAActionStyle(isPrimary: false))
                            }
                            if let npc = store.nearbyNPC {
                                Button("\(npc.isShop ? "🛒" : "💬") \(npc.nombre.components(separatedBy: " · ").first ?? "Hablar")") {
                                    activeDialogNPC = npc
                                }
                                .buttonStyle(GTAActionStyle(isPrimary: true))
                            }
                        }

                        let distText = store.distanceToObjectiveMeters >= 1000
                            ? String(format: "%.1f km", Double(store.distanceToObjectiveMeters) / 1000.0)
                            : "\(store.distanceToObjectiveMeters) m"
                        Text("\(store.gameMode == .story ? "📖" : "🗺️") \(obj.label)\(obj.showBeacon ? " · \(distText)" : "")")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(Color.black.opacity(0.62), in: Capsule())
                    }

                    Spacer()

                    if !store.showRealMapSatellite {
                        VStack(spacing: 5) {
                            if store.vehicleMode.isAircraft {
                                HoldAltitudeButton(label: "▲", delta: 1, controller: controller)
                                HoldAltitudeButton(label: "▼", delta: -1, controller: controller)
                            }
                            if store.vehicleMode != .onFoot {
                                Text("\(store.speedKmh) km/h")
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .foregroundStyle(.cyan)
                                    .padding(.horizontal, 7).padding(.vertical, 4)
                                    .background(.ultraThinMaterial, in: Capsule())
                            }
                            Button(boostOn ? "⚡" : "💨") {
                                boostOn.toggle()
                                controller.boostActive = boostOn
                            }
                            .buttonStyle(GTAIconPillStyle())
                        }
                    }
                }
                .padding(.horizontal, 10).padding(.bottom, 8)
            }
        }
        .onAppear {
            controller.attach(store: store)
            store.requestRealGPS()
        }
        .onChange(of: store.activePlacementKind) { _, _ in controller.syncStateFromStore() }
        .onChange(of: store.gameMode) { _, _ in controller.syncStateFromStore() }
        .sheet(isPresented: $showPhone) {
            SerenaPhoneSheet(controller: controller)
                .environmentObject(store)
        }
        .sheet(item: $activeDialogNPC) { npc in
            NPCDialogueSheet(npc: npc, controller: controller)
                .environmentObject(store)
                .presentationDetents([.medium, .large])
        }
    }
}

struct NPCDialogueSheet: View {
    let npc: WorldNPC
    let controller: CitySceneController
    @EnvironmentObject var store: GameWorldStore
    @Environment(\.dismiss) var dismiss

    var body: some View {
        let activeChapter = store.activeStoryChapter
        let isStoryTarget = (store.gameMode == .story && activeChapter?.npcId == npc.id)
        let isSideTarget = (store.activeSideQuest?.targetNpcId == npc.id)

        NavigationStack {
            List {
                Section("\(npc.barrio) · Reputación: \(store.reputation)") {
                    Text("“\(npc.saludo)”")
                        .font(.subheadline)
                    if isStoryTarget, let ch = activeChapter {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("📖 \(ch.cap) — \(ch.titulo)")
                                .font(.subheadline.bold())
                                .foregroundStyle(.yellow)
                            Text(ch.outro)
                                .font(.caption)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Opciones de Diálogo RPG") {
                    if isStoryTarget, let ch = activeChapter {
                        Button("▶ Avanzar Historia: \(ch.titulo) (+\(store.formatCLP(ch.cashCLP)))") {
                            store.completeActiveStoryChapter(withCharismaBonus: false)
                            controller.syncStateFromStore()
                            dismiss()
                        }
                        .bold()

                        if store.skills.carisma >= 2 || store.avatar.presetId == "isidora" {
                            Button("✨ [Carisma / Lore] Indagar secreto histórico (+25% Bono Extra)") {
                                store.completeActiveStoryChapter(withCharismaBonus: true)
                                controller.syncStateFromStore()
                                dismiss()
                            }
                            .foregroundStyle(.purple)
                        }
                    }

                    if isSideTarget, let sq = store.activeSideQuest {
                        Button("✓ Entregar Encargo: \(sq.titulo) (+\(store.formatCLP(sq.cashCLP)))") {
                            store.completeActiveSideQuest()
                            controller.syncStateFromStore()
                            dismiss()
                        }
                        .foregroundStyle(.mint)
                    }

                    if let sq = npc.sideQuest, store.activeSideQuest?.id != sq.id, !isStoryTarget {
                        Button("📜 Aceptar Encargo: \(sq.titulo) (\(store.formatCLP(sq.cashCLP)))") {
                            store.acceptSideQuest(sq)
                            controller.syncStateFromStore()
                            dismiss()
                        }
                    }

                    Button("💬 Conversar del barrio (+30% Social, +Amistad, +25 XP)") {
                        store.socialChat(with: npc)
                        controller.syncStateFromStore()
                        dismiss()
                    }
                }

                if !npc.shopItems.isEmpty {
                    Section("🛒 Comercio Local (\(store.avatar.presetId == "mateo" ? "15% Dcto. Arquitecto" : "Se guarda en Mochila"))") {
                        ForEach(npc.shopItems, id: \.self) { itemId in
                            if let item = ShopItem.catalog[itemId] {
                                let price = Int((Double(item.precioCLP) * (store.avatar.presetId == "mateo" ? 0.85 : 1.0)).rounded())
                                Button {
                                    if store.buyShopItem(itemId) {
                                        controller.syncStateFromStore()
                                    }
                                } label: {
                                    HStack {
                                        Text(item.icono).font(.title3)
                                        VStack(alignment: .leading) {
                                            Text(item.nombre).font(.subheadline.bold())
                                            Text(item.desc).font(.caption2).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text(store.formatCLP(price)).font(.caption.bold()).foregroundStyle(.yellow)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(npc.nombre)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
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
        VStack(spacing: 1) {
            Text(icon).font(.system(size: 8))
            ProgressView(value: max(0, min(100, value)), total: 100)
                .tint(barColor)
                .frame(width: 20)
        }
    }
}

struct HoldAltitudeButton: View {
    let label: String
    let delta: Float
    let controller: CitySceneController
    @GestureState private var isHolding = false

    var body: some View {
        Text(label)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.cyan)
            .frame(width: 44, height: 38)
            .background(isHolding ? Color.cyan.opacity(0.32) : Color.black.opacity(0.68), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.cyan, lineWidth: 1.2))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($isHolding) { _, state, _ in state = true }
            )
            .onChange(of: isHolding) { _, holding in
                controller.climbInput = holding ? delta : 0
            }
            .onDisappear {
                if controller.climbInput == delta { controller.climbInput = 0 }
            }
    }
}

struct SerenaPhoneSheet: View {
    @EnvironmentObject var store: GameWorldStore
    @Environment(\.dismiss) var dismiss
    let controller: CitySceneController
    @State private var tab = 0
    @State private var exportedJSONCache: String = "{}"
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            VStack {
                Picker("Sección", selection: $tab) {
                    Text("Modo & PJ").tag(0)
                    Text("Historia/RPG").tag(1)
                    Text("Mochila/Sims").tag(2)
                    Text("Barrios 1:1").tag(3)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if tab == 0 {
                    Form {
                        Section("Modo de Juego (Cambia cuando quieras)") {
                            Picker("Modo", selection: $store.gameMode) {
                                ForEach(GamePlayMode.allCases, id: \.self) { m in
                                    Text(m.rawValue).tag(m)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: store.gameMode) { _, _ in
                                store.saveToDisk()
                                controller.syncStateFromStore()
                            }
                        }

                        Section("4 Protagonistas con Historia y Barrio Propio") {
                            ForEach(CharacterPreset.all) { preset in
                                let step = store.storyStepByChar[preset.id] ?? 0
                                let total = WorldNPC.storiesByCharacter[preset.id]?.count ?? 4
                                let badge = (store.completedStories.contains(preset.id) || step >= total)
                                    ? "✓ Completada (\(total)/\(total))"
                                    : "Cap. \(step + 1)/\(total)"

                                Button {
                                    store.showRealMapSatellite = false
                                    controller.exitVehicle()
                                    store.applyPreset(preset)
                                    controller.rebuildAvatar(config: store.avatar)
                                    controller.teleport(x: preset.startX, z: preset.startZ, bringCar: true)
                                    controller.syncStateFromStore()
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text("\(preset.emoji) \(preset.nombre)").font(.headline)
                                            Spacer()
                                            Text(badge).font(.caption2.bold())
                                                .foregroundStyle(step >= total ? .green : .yellow)
                                            if store.avatar.presetId == preset.id {
                                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.yellow)
                                            }
                                        }
                                        Text("\(preset.startDistrict) · \(preset.rol)")
                                            .font(.caption.bold()).foregroundStyle(.mint)
                                        Text(preset.storyTitle).font(.caption).foregroundStyle(.yellow)
                                        Text(preset.storyDesc).font(.caption2).foregroundStyle(.secondary)
                                    }
                                    .padding(.vertical, 3)
                                }
                            }
                        }

                        Section("Personalizar Avatar") {
                            TextField("Nombre", text: $store.avatar.nombre)
                            Picker("Accesorio", selection: $store.avatar.sombrero) {
                                ForEach(HeadgearStyle.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                            }
                        }
                        .onChange(of: store.avatar) { _, newAvatar in
                            controller.rebuildAvatar(config: newAvatar)
                            store.saveToDisk()
                        }
                    }
                } else if tab == 1 {
                    Form {
                        Section("📖 \(store.currentPreset.storyTitle)") {
                            let doneStep = store.storyStepByChar[store.avatar.presetId] ?? 0
                            ForEach(Array(store.currentCharacterChapters.enumerated()), id: \.element.id) { idx, ch in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(ch.cap) · \(ch.titulo)").font(.subheadline.bold())
                                        Text(ch.objetivo).font(.caption2).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(idx < doneStep ? "✓" : (idx == doneStep ? "Activo" : store.formatCLP(ch.cashCLP)))
                                        .font(.caption.bold())
                                        .foregroundStyle(idx < doneStep ? .green : .yellow)
                                }
                            }
                        }

                        Section("Árbol de Habilidades RPG (Puntos: \(store.skillPoints))") {
                            Button("🏃 Atletismo Nv.\(store.skills.atletismo)/5 (+8% velocidad a pie)") {
                                store.upgradeSkill("atletismo"); controller.syncStateFromStore()
                            }
                            Button("🏎️ Conducción Nv.\(store.skills.conduccion)/5 (+8% velocidad auto)") {
                                store.upgradeSkill("conduccion"); controller.syncStateFromStore()
                            }
                            Button("🛩️ Pilotaje Nv.\(store.skills.pilotaje)/5 (+8% vuelo hidroavión/drone)") {
                                store.upgradeSkill("pilotaje"); controller.syncStateFromStore()
                            }
                            Button("✨ Carisma Nv.\(store.skills.carisma)/5 (+8% $/XP y diálogos secretos)") {
                                store.upgradeSkill("carisma"); controller.syncStateFromStore()
                            }
                        }
                    }
                } else if tab == 2 {
                    Form {
                        Section("Inventario Regional (Toca para consumir)") {
                            ForEach(Array(ShopItem.catalog.values).sorted(by: { $0.id < $1.id })) { item in
                                let count = store.inventory[item.id] ?? 0
                                Button {
                                    store.consumeInventoryItem(item.id)
                                    controller.syncStateFromStore()
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text("\(item.icono) \(item.nombre)")
                                            Text(item.desc).font(.caption2).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text("x\(count)").bold().foregroundStyle(count > 0 ? .green : .secondary)
                                    }
                                }
                                .disabled(count == 0)
                            }
                        }

                        Section("Estado de Ánimo: \(store.needs.moodLabel)") {
                            HStack { Text("⚡ Energía"); Spacer(); Text("\(Int(store.needs.energia))%") }
                            HStack { Text("🍔 Hambre"); Spacer(); Text("\(Int(store.needs.hambre))%") }
                            HStack { Text("🎉 Diversión"); Spacer(); Text("\(Int(store.needs.diversion))%") }
                            HStack { Text("💬 Social"); Spacer(); Text("\(Int(store.needs.social))%") }
                            Button("🛏️ Descansar en Depto Av. del Mar (+100% Energía)") {
                                store.restAtApartment(); controller.syncStateFromStore()
                            }
                        }

                        Section("Amistades en La Serena & Coquimbo") {
                            ForEach(store.friendships.sorted(by: { $0.key < $1.key }), id: \.key) { name, val in
                                HStack { Text(name); Spacer(); Text("\(val)%").foregroundStyle(.green) }
                            }
                        }
                    }
                } else {
                    Form {
                        Section("Viaje Rápido Escala Real 1:1 (Google Maps)") {
                            ForEach(SectorBookmark.all) { s in
                                Button {
                                    store.showRealMapSatellite = false
                                    controller.teleport(x: s.x, z: s.z)
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(s.nombre).font(.subheadline.bold())
                                        Text(s.detalle).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        Section("Flota Aérea, Anfibia y Terrestre") {
                            Button("🛩️ Despegar en Hidroavión Costero Bahía") {
                                store.showRealMapSatellite = false
                                controller.callAndBoard(.seaplane); dismiss()
                            }
                            Button("🚁 Despegar en Helicóptero Elqui Air") {
                                store.showRealMapSatellite = false
                                controller.callAndBoard(.helicopter); dismiss()
                            }
                            Button("🛸 Despegar en Drone Gigante Sky-Quad") {
                                store.showRealMapSatellite = false
                                controller.callAndBoard(.giantDrone); dismiss()
                            }
                            Button("🚗 Conducir Deportivo Costero GT") {
                                store.showRealMapSatellite = false
                                controller.callAndBoard(.car); dismiss()
                            }
                        }
                        Section("Editor 3D Sólido & Gestión de Partida") {
                            Button("+ Colocar Casa Colonial Sólida al tocar suelo") {
                                store.showRealMapSatellite = false
                                store.activePlacementKind = "colonial"; dismiss()
                            }
                            Button("+ Colocar Torre Costera Sólida al tocar suelo") {
                                store.showRealMapSatellite = false
                                store.activePlacementKind = "tower"; dismiss()
                            }
                            if !store.customProps.isEmpty {
                                Button("🗑 Borrar construcciones 3D (\(store.customProps.count))", role: .destructive) {
                                    store.clearCustomProps()
                                    controller.rebuildCustomProps(props: [])
                                }
                            }
                            ShareLink(item: exportedJSONCache) {
                                Label("Exportar partida 1:1 en JSON", systemImage: "square.and.arrow.up")
                            }
                            Button("🔄 Reiniciar progreso RPG", role: .destructive) {
                                confirmReset = true
                            }
                        }
                    }
                    .onAppear {
                        exportedJSONCache = store.exportJSONString()
                    }
                }
            }
            .navigationTitle("SerenaLife 3D 1:1")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cerrar") { dismiss() } } }
            .alert("¿Reiniciar todo el progreso RPG?", isPresented: $confirmReset) {
                Button("Reiniciar", role: .destructive) {
                    controller.exitVehicle()
                    store.resetRPGProgress()
                    let p = store.currentPreset
                    controller.teleport(x: p.startX, z: p.startZ, bringCar: true)
                    controller.rebuildCustomProps(props: [])
                    controller.syncStateFromStore()
                    dismiss()
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se reiniciarán misiones, nivel y monedas en tu dispositivo.")
            }
        }
    }
}

struct GTAIconPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14))
            .frame(width: 31, height: 31)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8.5))
            .overlay(RoundedRectangle(cornerRadius: 8.5).stroke(Color(red: 0.92, green: 0.73, blue: 0.36).opacity(0.45), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
    }
}

struct GTAActionStyle: ButtonStyle {
    let isPrimary: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.bold())
            .padding(.horizontal, 11).padding(.vertical, 7)
            .background(isPrimary ? Color(red: 0.92, green: 0.73, blue: 0.36) : Color(red: 0.20, green: 0.80, blue: 0.82), in: Capsule())
            .foregroundStyle(.black)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}
