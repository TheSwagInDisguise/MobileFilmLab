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
                syncLookControl();camera.updateLook(store.selected,store.preferences);camera.start()
            }
            .onChange(of:phase) {_,phase in camera.setForeground(phase == .active)}
            .onChange(of:store.selected) {_,r in camera.updateLook(r,store.preferences);syncLookControl()}
            .onChange(of:store.custom) {_,_ in syncLookControl()}
            .onChange(of:store.preferences) {_,p in camera.updateLook(store.selected,p)}
            .onChange(of:camera.selectedID) {_,_ in
                if !camera.capabilities.supports(store.preferences.format) {store.preferences.format = .jpeg}
                store.normalize()
            }
            .onOpenURL {store.importURL($0)}
            .alert("MobileFilmLab",isPresented:Binding(get:{store.error != nil},set:{if !$0 {store.error=nil}})) {Button("OK",role:.cancel) {store.error=nil}} message:{Text(store.error ?? "")}
    }}
    /// Mirrors the full recipe library (80 built-in looks + custom) onto the iPhone Camera Control.
    private func syncLookControl() {
        let all=store.allRecipes
        camera.configureLookControl(ids:all.map(\.id),titles:all.map(\.displayName),selected:store.selected.id)
    }
}
enum FilmTheme {static let accent=Color(red:0.85,green:0.97,blue:0.63);static let panel=Color(red:0.07,green:0.09,blue:0.09);static let muted=Color(white:0.72)}
