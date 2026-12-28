import SwiftUI
import FilmLabCore

/// A small pebbled tile, drawn once. The camera screen refreshes its readouts often; this must not redraw with them.
struct CameraBodyTexture: View {
    private static let tile: UIImage = {
        let side: CGFloat = 48, step: CGFloat = 6
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            UIColor(red: 0.105, green: 0.098, blue: 0.090, alpha: 1).setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
            for row in 0..<Int(side / step) {
                for column in 0...Int(side / step) {
                    let shade = CGFloat((row * 7 + (column % 8) * 13) % 5) / 5
                    UIColor(white: 0.17 + shade * 0.05, alpha: 0.55).setFill()
                    let x = CGFloat(column) * step - (row.isMultiple(of: 2) ? 0 : step / 2)
                    UIBezierPath(ovalIn: CGRect(x: x - 2.1, y: CGFloat(row) * step + 0.8, width: 4.2 + shade, height: 3.8)).fill()
                }
            }
        }
    }()
    var body: some View { Image(uiImage: Self.tile).resizable(resizingMode: .tile).accessibilityHidden(true) }
}

struct FrameCounter: View {
    var roll: FilmRoll?
    var body: some View {
        VStack(spacing: 0) {
            Text("\(roll?.remaining ?? 0)").font(.system(size: 20, weight: .semibold, design: .monospaced))
                .foregroundStyle((roll?.remaining ?? 0) <= 3 ? Color.red : FilmTheme.amber).contentTransition(.numericText(countsDown: true))
                .animation(.default, value: roll?.remaining)
            Text("OF \(roll?.length ?? 0)").font(.system(size: 8, weight: .medium, design: .monospaced)).foregroundStyle(FilmTheme.muted)
        }.frame(minWidth: 38)
    }
}

/// The phone's own thermal state. A hot sensor is a real limit on long shooting sessions.
struct TemperatureGauge: View {
    @State private var state = ProcessInfo.processInfo.thermalState
    private var level: Int {
        switch state { case .nominal: return 0; case .fair: return 1; case .serious: return 2; case .critical: return 3; @unknown default: return 1 }
    }
    var body: some View {
        ZStack {
            Circle().fill(.black.opacity(0.8))
            Circle().stroke(.white.opacity(0.2), lineWidth: 1.5)
            Circle().trim(from: 0, to: 0.12).stroke(Color.red, lineWidth: 3).padding(5).rotationEffect(.degrees(2))
            Text("TEMP").font(.system(size: 7, weight: .medium, design: .monospaced)).offset(y: 14)
            Capsule().fill(Color.red).frame(width: 1.5, height: 19).offset(y: -9)
                .rotationEffect(.degrees(-120 + Double(level) * 80)).animation(.spring, value: level)
            Circle().fill(FilmTheme.ivory).frame(width: 5, height: 5)
        }.frame(width: 54, height: 54)
            .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification).receive(on: RunLoop.main)) { _ in state = ProcessInfo.processInfo.thermalState }
            .accessibilityElement(children: .ignore).accessibilityLabel("Phone temperature")
            .accessibilityValue(["Normal", "Warm", "Hot", "Too hot"][level])
    }
}

struct FilmLoaderView: View {
    @EnvironmentObject var store: FilmLabStore
    @Environment(\.dismiss) var dismiss
    @State private var stockID = FilmStock.all[0].id
    @State private var push = 0
    @State private var length = 36
    @State private var confirming = false
    var body: some View {
        NavigationStack {
            List {
                if let roll = store.roll {
                    Section("In the camera") {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(roll.settings.stock.name).font(.headline)
                            Text(roll.isFinished ? "Roll \(roll.number) is finished. Load film to keep shooting." : "Roll \(roll.number) · \(roll.remaining) of \(roll.length) frames left · \(roll.settings.pushLabel)")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Film") {
                    ForEach(FilmStock.all) { stock in
                        Button { stockID = stock.id } label: {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(stock.name).font(.system(.body, design: .serif).weight(.semibold))
                                    Text(stock.blurb).font(.footnote).foregroundStyle(.secondary)
                                    Text("ISO \(stock.iso) · \(balance(stock))").font(.caption.monospaced()).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: stockID == stock.id ? "checkmark.circle.fill" : "circle").foregroundStyle(stockID == stock.id ? FilmTheme.amber : Color.secondary)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("film-" + stock.id).accessibilityAddTraits(stockID == stock.id ? .isSelected : [])
                    }
                }
                Section {
                    Picker("Frames", selection: $length) { ForEach(FilmRoll.lengths, id: \.self) { Text("\($0)").tag($0) } }
                    Picker("Development", selection: $push) { ForEach(-1...2, id: \.self) { Text(FilmSettings(stockID: stockID, push: $0).pushLabel).tag($0) } }
                } footer: {
                    Text("Development applies to the whole roll. Pushing gives more contrast and grain and loses shadow detail; pulling does the opposite.")
                }
                Section {
                    Button("Switch to digital looks") { store.setFilmMode(false); dismiss() }.accessibilityIdentifier("useDigital")
                } footer: { Text("Your roll stays loaded. The films are original simulations, not profiles of commercial stocks.") }
            }
            .safeAreaInset(edge: .bottom) {
                Button { if let roll = store.roll, roll.exposed > 0, !roll.isFinished { confirming = true } else { load() } } label: {
                    Text("Load \(FilmStock.with(id: stockID).name)").font(.headline).frame(maxWidth: .infinity).frame(height: 34)
                }.buttonStyle(.borderedProminent).foregroundStyle(.black).padding().background(.bar).disabled(store.processing).accessibilityIdentifier("loadFilm")
            }
            .navigationTitle("Load film").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .confirmationDialog("Rewind this roll early?", isPresented: $confirming, titleVisibility: .visible) {
                Button("Rewind and load new film", role: .destructive) { load() }
                Button("Keep shooting this roll", role: .cancel) {}
            } message: { Text("The \(store.roll?.remaining ?? 0) unused frames are lost. Photographs you have taken are kept.") }
        }.tint(FilmTheme.amber)
            .onAppear { if let roll = store.roll { stockID = roll.settings.stock.id; push = roll.settings.push; length = roll.length } }
    }
    private func balance(_ stock: FilmStock) -> String {
        stock.process == .monochrome ? "Black & white" : stock.balanceKelvin < 4000 ? "Tungsten \(stock.balanceKelvin)K" : "Daylight \(stock.balanceKelvin)K"
    }
    private func load() { store.loadFilm(FilmSettings(stockID: stockID, push: push), length: length); dismiss() }
}
