import Foundation
import Darwin

@main
struct GuideProbe {
    static func main() async throws {
        // A summer fixture and winter system date cross the UK clock change.
        let iso = ISO8601DateFormatter()
        let snapshot = Int64(iso.date(from: "2026-07-10T12:00:00Z")!.timeIntervalSince1970)
        let current = iso.date(from: "2026-12-27T05:15:00Z")!
        for zone in ["America/Vancouver", "America/Los_Angeles"] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: zone)!
            let sample = GuideTime(snapshot: snapshot, current: current, calendar: calendar)
            let replay = Date(timeIntervalSince1970: Double(sample.now))
            for component in [Calendar.Component.hour, .minute, .second] {
                precondition(calendar.component(component, from: replay) == calendar.component(component, from: current))
            }
            for elapsed in [0.0, 3600.0] {
                let system = current.addingTimeInterval(elapsed)
                let live = GuideTime(snapshot: snapshot, current: system, live: true, calendar: calendar)
                precondition(live.now == Int64(system.timeIntervalSince1970))
            }
            print("\(zone): system and replay hour \(calendar.component(.hour, from: replay))")
        }
        let paths = CommandLine.arguments.dropFirst()
        guard paths.count == 3 else {
            print("Usage: GuideProbe <UK.sqlite> <stress-50k.sqlite> <stress-100k.sqlite>")
            exit(1)
        }
        let stores = paths.map { GuideStore(fixture: URL(fileURLWithPath: $0)) }
        let uk = try await stores[0].catalogue()
        precondition(uk.channels.count == 297)
        precondition(uk.channels.filter(\.hasGuide).count == 55)
        let coverage = GuideWindow(rows: 0..<30, start: uk.snapshot - 3600, end: uk.snapshot + 3600)
        let real = try await stores[0].listings(in: coverage)
        precondition(!real.isEmpty)
        try assertWindow(coverage, listings: real, catalogue: uk)
        let sparseChannels = uk.channels[coverage.rows].filter { real[$0.id] != nil }.enumerated()
            .filter { $0.offset.isMultiple(of: 2) }.map(\.element).reversed()
        let sparse = try await stores[0].listings(in: coverage, ordinals: sparseChannels.map(\.ordinal))
        let expected = Set(sparseChannels.map(\.id))
        precondition(sparse == real.filter { expected.contains($0.key) })
        print("UK fixture: \(uk.channels.count) channels, \(real.values.flatMap { $0 }.count) programmes in sampled window")

        // A filter must keep the channel's original database ordinal and the user's order.
        let ids = Set(sparseChannels.map(\.id))
        let reordered = Catalogue(channels: uk.channels.ordered(by: Array(sparseChannels.map(\.id))), snapshot: uk.snapshot)
        let stars = ChannelFilter.favourites.channels(in: reordered, favourites: ids)
        precondition(stars == Array(sparseChannels))
        precondition(ChannelFilter.all.channels(in: reordered, favourites: ids) == reordered.channels)
        let singleGroup = Catalogue(channels: Array(uk.channels.prefix(2)), snapshot: uk.snapshot)
        let name = uk.channels[0].category
        precondition(singleGroup.categoryNames == [name])
        precondition(ChannelFilter.category(name).channels(in: singleGroup, favourites: []) == singleGroup.channels)
        precondition(ChannelFilter.favourites.channels(in: singleGroup, favourites: []).isEmpty)
        let singleStar = ChannelFilter.favourites.channels(in: singleGroup, favourites: [uk.channels[1].id])
        precondition(singleStar == [uk.channels[1]])
        print("Shared channel filters preserved order and ordinals, including single-category sources.")

        let pair = [uk.channels[1].id, uk.channels[0].id]
        let ranked = ChannelFilter.favourites.channels(in: uk, favourites: ids.union(pair),
                                                       favouriteOrder: [pair[0], "gone", pair[1], pair[0]])
        precondition(Array(ranked.prefix(2)).map(\.id) == pair)
        precondition(Set(ranked.map(\.id)) == ids.union(pair) && ranked.count == ids.union(pair).count)
        precondition(Array(ranked.dropFirst(2)) == uk.channels.filter { ids.contains($0.id) && !pair.contains($0.id) })
        let favouritesListings = try await stores[0].listings(in: coverage, ordinals: ranked.map(\.ordinal))
        precondition(favouritesListings == real.filter { ids.contains($0.key) || pair.contains($0.key) })
        precondition(ChannelFilter.all.channels(in: uk, favourites: ids, favouriteOrder: pair) == uk.channels)
        print("Favourite ranks skip stale IDs, append new favourites and preserve the full lineup and listings.")

        var maximums: [Int] = []
        for (index, store) in stores.dropFirst().enumerated() {
            let catalogue = try await store.catalogue()
            precondition(catalogue.channels.count == 500)
            let first = footprint()
            var durations: [Double] = []
            var maxRecords = 0
            var samples: [UInt64] = []
            for pass in 0..<12 {
                for top in stride(from: 0, to: 500, by: 10) {
                    let window = GuideWindow(rows: max(0, top - 10)..<min(500, top + 21),
                                             start: catalogue.snapshot + Int64(pass % 5 * 1800) - 7200,
                                             end: catalogue.snapshot + Int64(pass % 5 * 1800) + 7200)
                    let start = DispatchTime.now().uptimeNanoseconds
                    let results = try await store.listings(in: window, ordinals: catalogue.channels[window.rows].map(\.ordinal))
                    durations.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
                    try assertWindow(window, listings: results, catalogue: catalogue)
                    maxRecords = max(maxRecords, results.values.reduce(0) { $0 + $1.count })
                }
                samples.append(footprint())
            }
            precondition(maxRecords <= 31 * 8)
            let sorted = durations.sorted()
            let p95 = sorted[Int(Double(sorted.count - 1) * 0.95)]
            let stable = samples.suffix(6)
            let drift = stable.max()! - stable.min()!
            precondition(drift < 8 * 1024 * 1024, "Process footprint did not settle")
            maximums.append(maxRecords)
            print("\(index == 0 ? 50000 : 100000) stored: \(maxRecords) max returned; query p95 \(String(format: "%.2f", p95)) ms; process \(first / 1024) → \(samples.last! / 1024) KiB; last six passes varied by \(drift / 1024) KiB")
        }
        precondition(maximums[0] == maximums[1], "More stored days expanded the in-memory window")
    }

    static func assertWindow(_ window: GuideWindow, listings: [String: [Programme]], catalogue: Catalogue) throws {
        let expected = Set(catalogue.channels[window.rows].map(\.id))
        precondition(Set(listings.keys).isSubset(of: expected))
        for programme in listings.values.joined() {
            precondition(programme.start < window.end && programme.end > window.start)
        }
    }

    static func footprint() -> UInt64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        precondition(status == KERN_SUCCESS)
        return info.phys_footprint
    }
}
