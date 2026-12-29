import Foundation

/// Opt-in network test. Uses the exact production transport and pins without
/// touching the cache, connecting to a device or sending a signing request.
@main
enum DeveloperImageTests {
    static func main() {
        setbuf(stdout, nil)
        guard DeveloperImage.checkSource() else {
            print("Developer image download or verification failed")
            exit(1)
        }
    }
}
