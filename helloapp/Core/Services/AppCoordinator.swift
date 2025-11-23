import SwiftUI
import Combine

class AppCoordinator: ObservableObject {
    @Published var permissionsGranted: Bool = false
    @Published var showSettings: Bool = false
    
    private var cancellables = Set<AnyCancellable>()
    
    init() {
        PermissionsService.shared.$hasScreenRecordingPermission
            .combineLatest(PermissionsService.shared.$hasAccessibilityPermission)
            .map { $0 && $1 }
            .assign(to: \.permissionsGranted, on: self)
            .store(in: &cancellables)
    }
    
    func openSettings() {
        showSettings = true
    }
}

