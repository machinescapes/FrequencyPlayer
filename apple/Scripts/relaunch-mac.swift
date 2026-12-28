import AppKit

let builds = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .appendingPathComponent(".build", isDirectory: true).resolvingSymlinksInPath()
let product = "Build/Products/Debug/Frequency.app"
let target = builds.appendingPathComponent("mac").appendingPathComponent(product)
guard let bundle = Bundle(url: target), let identifier = bundle.bundleIdentifier else {
    print("Missing Frequency build at \(target.path)")
    exit(1)
}

// Limit restarts to this checkout's debug products, including earlier trial builds.
let running = NSRunningApplication.runningApplications(withBundleIdentifier: identifier).filter { app in
    guard let url = app.bundleURL?.resolvingSymlinksInPath() else { return false }
    return url.path.hasPrefix(builds.path + "/") && url.path.hasSuffix("/" + product)
}
for app in running { app.terminate() }
let deadline = Date().addingTimeInterval(8)
while running.contains(where: { !$0.isTerminated }) {
    guard Date() < deadline else {
        print("Frequency is waiting to close. Finish any open dialog and run the task again.")
        exit(1)
    }
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
}

let launch = Process()
launch.executableURL = URL(fileURLWithPath: "/usr/bin/open")
launch.arguments = ["-n", target.path]
try launch.run()
launch.waitUntilExit()
exit(launch.terminationStatus)
