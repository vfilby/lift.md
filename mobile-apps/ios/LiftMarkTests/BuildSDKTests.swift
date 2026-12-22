import XCTest

/// Guards the toolchain CI and TestFlight builds use. See
/// spec/services/ai-plan-editing.md (`ApplePrivateCloudEngine`) and GH #460.
final class BuildSDKTests: XCTestCase {

    /// A build made against an SDK older than iOS 27 compiles the
    /// `ApplePrivateCloudEngine` stand-in, which reports PCC as unavailable on
    /// every device. Fail the test run so that can't ship silently.
    func testBuiltWithIOS27SDK() {
        #if canImport(FoundationModels, _version: 2.0)
        // iOS 27 SDK: the real Private Cloud Compute engine is compiled in.
        #else
        XCTFail("Built with an SDK older than iOS 27: Private Cloud Compute would ship as a stand-in. Use Xcode 27+.")
        #endif
    }
}
