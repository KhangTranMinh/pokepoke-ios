// App/PokePokeApp.swift
import SwiftUI
import AppShell
import Core

@main
struct PokePokeApp: App {
    private let config = AppConfig.fromInfoPlist()
    var body: some Scene {
        WindowGroup { RootView(config: config) }
    }
}
