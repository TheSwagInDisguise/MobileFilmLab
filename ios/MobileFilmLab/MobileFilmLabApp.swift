import SwiftUI
import FilmLabCore

@main struct MobileFilmLabApp:App {
    @StateObject private var store=FilmLabStore()
    @StateObject private var camera=CameraController()
    @Environment(\.scenePhase) private var phase
    var body:some Scene {WindowGroup {
        CameraView().environmentObject(store).environmentObject(camera).preferredColorScheme(.dark)
            .task {
                camera.onLookPicked={id in if let r=store.allRecipes.first(where:{$0.id==id}),r != store.selected {store.select(r)}}
                // Beta 5: move an untouched Original JPEG setting onto the new Natural burst default once.
                if !UserDefaults.standard.bool(forKey:"mfl.naturalBurstDefaultApplied") {
                    UserDefaults.standard.set(true,forKey:"mfl.naturalBurstDefaultApplied")
                    if store.preferences.pipeline == .original && !store.preferences.format.writesRaw {store.preferences.pipeline = .naturalBurst;store.normalize()}
                }
                // Film camera mode is the default; applied once so a later switch to digital looks sticks.
                if !UserDefaults.standard.bool(forKey:"mfl.filmDefaultApplied") {
                    UserDefaults.standard.set(true,forKey:"mfl.filmDefaultApplied");store.setFilmMode(true)
                }
                syncLookControl();camera.updateLook(store.selected,store.preferences);camera.start()
            }
            .onChange(of:phase) {_,phase in camera.setForeground(phase == .active)}
            .onChange(of:store.selected) {_,r in camera.updateLook(r,store.preferences);syncLookControl()}
            .onChange(of:store.custom) {_,_ in syncLookControl()}
            .onChange(of:store.preferences) {_,p in camera.updateLook(store.selected,p)}
            .onChange(of:store.filmMode) {_,_ in syncLookControl()}
            .onChange(of:camera.selectedID) {_,_ in
                if !camera.capabilities.supports(store.preferences.format) {store.preferences.format = .jpeg}
                store.normalize()
            }
            .onOpenURL {store.importURL($0)}
            .alert("MobileFilmLab",isPresented:Binding(get:{store.error != nil},set:{if !$0 {store.error=nil}})) {Button("OK",role:.cancel) {store.error=nil}} message:{Text(store.error ?? "")}
    }}
    /// Mirrors the full recipe library (80 built-in looks + custom) onto the iPhone Camera Control.
    private func syncLookControl() {
        // Film can only be changed by loading a roll, so the Look picker is withdrawn while one is in use.
        let all=store.filmMode ? [] : store.allRecipes
        camera.configureLookControl(ids:all.map(\.id),titles:all.map(\.displayName),selected:store.selected.id)
    }
}
enum FilmTheme {static let accent=Color(red:0.85,green:0.97,blue:0.63);static let panel=Color(red:0.07,green:0.09,blue:0.09);static let muted=Color(white:0.72);static let ivory=Color(red:0.93,green:0.90,blue:0.83);static let amber=Color(red:0.98,green:0.80,blue:0.45)}
