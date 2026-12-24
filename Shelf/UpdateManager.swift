//
//  UpdateManager.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import Foundation
import SwiftUI
import AppKit
import Combine

struct AvailableUpdate: Equatable {
    let version: String
    let downloadURL: URL?
    let releasePageURL: URL?
}

final class UpdateManager: ObservableObject {
    static let shared = UpdateManager()
    
    private let repoOwner = "DriZ"
    private let repoName = "Shelf"
    
    @AppStorage("checkForUpdatesEnabled") var checkForUpdatesEnabled: Bool = true
    @AppStorage("autoUpdateEnabled") var autoUpdateEnabled: Bool = true
    
    @Published var statusMessage: String = ""
    @Published var availableUpdate: AvailableUpdate?
    @Published var launchAlertUpdate: AvailableUpdate?
    
    private var didShowLaunchAlert = false
    private var updateAlertCancellable: Any?
    private var isShowingUpdateAlert = false
    
    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }
    
    private init() {}
    
    func checkOnLaunchIfNeeded() {
        guard checkForUpdatesEnabled else { return }
        checkForUpdates(silent: true, allowLaunchAlert: true)
    }
    
    func checkForUpdates(silent: Bool = true, allowLaunchAlert: Bool = false) {
        let lang = LanguageManager.shared
        guard let url = URL(string: "https://api.github.com/repos/\(repoOwner)/\(repoName)/releases/latest") else { return }
        
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github.v3+json", forHTTPHeaderField: "Accept")
        
        URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            guard let self = self, let data = data, error == nil else { return }
            
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tagName = json["tag_name"] as? String else { return }
            
            let latestVersion = tagName.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
            let zipAsset = (json["assets"] as? [[String: Any]])?
                .first(where: { ($0["name"] as? String)?.hasSuffix(".zip") == true })
            let downloadUrl = (zipAsset?["browser_download_url"] as? String).flatMap(URL.init(string:))
            let releasePageUrl = (json["html_url"] as? String).flatMap(URL.init(string:))
            
            DispatchQueue.main.async {
                if self.isNewerVersion(latest: latestVersion, current: self.currentVersion) {
                    let update = AvailableUpdate(
                        version: latestVersion,
                        downloadURL: downloadUrl,
                        releasePageURL: releasePageUrl
                    )
                    self.availableUpdate = update
                    self.statusMessage = String(format: lang.localized("update_available"), latestVersion)
                    
                    if self.autoUpdateEnabled {
                        self.installUpdate(update)
                    } else if allowLaunchAlert && !self.didShowLaunchAlert {
                        self.didShowLaunchAlert = true
                        self.launchAlertUpdate = update
                    }
                } else {
                    self.availableUpdate = nil
                    if !silent {
                        self.statusMessage = String(format: lang.localized("up_to_date"), self.currentVersion)
                    }
                }
            }
        }.resume()
    }
    
    func installAvailableUpdate() {
        guard let update = availableUpdate else { return }
        installUpdate(update)
    }
    
    func dismissLaunchAlert() {
        launchAlertUpdate = nil
    }
    
    private func installUpdate(_ update: AvailableUpdate) {
        if let downloadUrl = update.downloadURL {
            downloadAndInstallUpdate(from: downloadUrl)
        } else if let htmlUrl = update.releasePageURL {
            NSWorkspace.shared.open(htmlUrl)
        }
    }
    
    private func isNewerVersion(latest: String, current: String) -> Bool {
        return latest.compare(current, options: .numeric) == .orderedDescending
    }
    
    private func downloadAndInstallUpdate(from url: URL) {
        URLSession.shared.downloadTask(with: url) { tempURL, _, error in
            guard let tempURL = tempURL, error == nil else { return }
            
            let fileManager = FileManager.default
            let tempDir = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try? fileManager.createDirectory(at: tempDir, withIntermediateDirectories: true)
            
            let zipPath = tempDir.appendingPathComponent("update.zip")
            try? fileManager.moveItem(at: tempURL, to: zipPath)
            
            // Распаковываем через встроенный ditto
            let unzipProcess = Process()
            unzipProcess.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            unzipProcess.arguments = ["-xk", zipPath.path, tempDir.path]
            try? unzipProcess.run()
            unzipProcess.waitUntilExit()
            
            // Находим .app внутри распакованного архива
            guard let contents = try? fileManager.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil),
                  let newAppURL = contents.first(where: { $0.pathExtension == "app" }) else { return }
            
            let currentAppURL = Bundle.main.bundleURL
            
            DispatchQueue.main.async {
                self.replaceAndRelaunch(newAppURL: newAppURL, currentAppURL: currentAppURL, tempDir: tempDir)
            }
        }.resume()
    }
    
    private func replaceAndRelaunch(newAppURL: URL, currentAppURL: URL, tempDir: URL) {
        let pid = ProcessInfo.processInfo.processIdentifier
        let script = """
        while kill -0 \(pid) 2>/dev/null; do sleep 0.1; done
        rm -rf "\(currentAppURL.path)"
        mv "\(newAppURL.path)" "\(currentAppURL.path)"
        xattr -cr "\(currentAppURL.path)"
        rm -rf "\(tempDir.path)"
        open "\(currentAppURL.path)"
        """

        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", script]
        try? task.run()

        NSApp.terminate(nil)
    }
}
