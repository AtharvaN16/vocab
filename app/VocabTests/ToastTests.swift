import Testing
@testable import Vocab

@MainActor
struct ToastTests {
    private func settled(_ toaster: Toaster, _ toast: Toast, undo: (() -> Void)? = nil) async throws {
        toaster.show(toast, undo: undo)
        try await Task.sleep(for: .milliseconds(50))
    }

    @Test func onlyOneShapeIsUp() async throws {
        let toaster = Toaster()
        try await settled(toaster, .pill("Added to", "Nature"))
        #expect(toaster.pillShown && !toaster.shown)
        #expect(toaster.pill.spoken == "Added to Nature")
        try await settled(toaster, .removed("loam"), undo: {})
        #expect(toaster.shown && !toaster.pillShown)
        try await settled(toaster, .pill("Already in", "Nature"))
        #expect(toaster.pillShown && !toaster.shown)
        #expect(toaster.toast.text == "loam" && toaster.undo != nil)
        toaster.dismiss()
        #expect(!toaster.pillShown && !toaster.shown && !toaster.takesTouches)
    }
}
