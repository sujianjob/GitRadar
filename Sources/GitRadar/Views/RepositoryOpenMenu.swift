import SwiftUI

struct RepositoryOpenMenu: View {
    @ObservedObject var store: RadarStore
    let path: String

    var body: some View {
        if let editor = store.preferredEditor { launch(editor) }
        if let terminal = store.preferredTerminal { launch(terminal) }
        alternatives("用其他编辑器打开", store.installedEditors, excluding: store.preferredEditor)
        alternatives("用其他终端打开", store.installedTerminals, excluding: store.preferredTerminal)
    }

    private func launch(_ app: ExternalApp) -> some View {
        Button { ExternalLauncher.openRepository(path: path, with: app) } label: {
            Label("在 \(app.name) 中打开", systemImage: app.sfSymbol)
        }
    }

    @ViewBuilder
    private func alternatives(_ title: String, _ apps: [ExternalApp], excluding preferred: ExternalApp?) -> some View {
        let others = apps.filter { $0.id != preferred?.id }
        if !others.isEmpty {
            Menu(title) { ForEach(others) { app in launch(app) } }
        }
    }
}
