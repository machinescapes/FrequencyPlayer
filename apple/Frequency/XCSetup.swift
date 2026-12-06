import SwiftUI
import OSLog
#if !os(tvOS)
import UniformTypeIdentifiers
#endif

struct XCSetup: View {
    private static let log = Logger(subsystem: "wtf.frequency", category: "XC")
    private enum Action { case signIn, categories }
    let account: XCAccount?
    let lineup: XCLineup?
    let savedChannels: [Channel]
    let connect: (XCAccount, XCLineup) async throws -> Void
    let useUK: () throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var portal = ""
    @State private var username = ""
    @State private var password = ""
    @State private var userAgent = ""
    @State private var failure: String?
    @State private var pending: XCAccount?
    @State private var pendingAction: Action = .signIn
    @State private var categoryAccount: XCAccount?
    @State private var categories: [XCChannelCategory] = []
    @State private var categoryFilter = ""
    @State private var confirmHTTP = false
    @State private var busy = false
    @State private var draft: XCLineup?
    @State private var group: XCLineup.Group?
    @State private var groupChannels: [XCChannel] = []
    @State private var channelNames: [Int: String] = [:]
    @State private var reviewingOrder = false
    @State private var channelSearch = ""
    @State private var showingTransfer = false
    @State private var setupCode = ""
    #if !os(tvOS)
    @State private var fileIntent: FileIntent = .setup
    @State private var choosingFile = false
    @State private var exportingFile = false
    @State private var exportFile: XCSetupFile?
    @State private var folderConnected = XCSetupFolder.isConnected
    private enum FileIntent { case setup, folder }
    #endif

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(group?.name ?? (reviewingOrder ? "Order channels" : categoryAccount == nil ? "XC sign-in" : "Choose a channel category"))
                        .font(.title.weight(.semibold))
                    Spacer()
                    Button("Done") { dismiss() }
                        .buttonStyle(ControlStyle())
                        .disabled(busy)
                }

                if let failure {
                    Text(failure)
                        .foregroundStyle(Palette.muted)
                        .accessibilityIdentifier("xc.error")
                }
                if let group {
                    channelPicker(for: group)
                } else if reviewingOrder {
                    orderEditor
                } else if let categoryAccount {
                    categoryPicker(for: categoryAccount)
                } else {
                    signInFields
                }
                transferControls
            }
            .padding(24)
            .frame(maxWidth: 650, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(Palette.text)
        .background(Palette.background)
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 420)
        #endif
        .interactiveDismissDisabled(busy)
        .onAppear {
            portal = account?.portal.absoluteString ?? ""
            username = account?.username ?? ""
            password = account?.password ?? ""
            userAgent = account?.userAgent ?? ""
            draft = lineup
            channelNames = Dictionary(uniqueKeysWithValues: savedChannels.compactMap { channel in
                guard channel.id.hasPrefix("xc:"), let id = Int(channel.id.dropFirst(3)) else { return nil }
                return (id, channel.title)
            })
        }
        #if !os(tvOS)
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: fileIntent == .folder ? [.folder] : [.json]) { result in
            handleFile(result)
        }
        .fileExporter(isPresented: $exportingFile, document: exportFile, contentType: .json,
                      defaultFilename: "Frequency Setup") { result in
            if case .failure = result { failure = XCLineupError.unavailableFile.localizedDescription }
        }
        #endif
        .alert("Use an HTTP portal?", isPresented: $confirmHTTP) {
            Button("Continue over HTTP") {
                if let pending { start(pending, action: pendingAction) }
                pending = nil
            }
            .accessibilityIdentifier("xc.confirmHTTP")
            Button("Cancel", role: .cancel) { pending = nil }
        } message: {
            Text("The provider will receive your username and password over an unencrypted connection.")
        }
    }

    private var signInFields: some View {
        VStack(alignment: .leading, spacing: 16) {
            field("Portal URL", name: "xc.portal") { TextField("https://provider.example:443", text: $portal) }
            field("Username", name: "xc.username") { TextField("Username", text: $username) }
            field("Password", name: "xc.password") { SecureField("Password", text: $password) }
            field("User-Agent (optional)", name: "xc.userAgent") {
                TextField("Provider’s required User-Agent", text: $userAgent)
            }
            HStack {
                Button("Sign in") { submit(action: .signIn) }
                    .buttonStyle(ControlStyle(primary: true))
                    .accessibilityIdentifier("xc.submit")
                if busy { ProgressView().tint(Palette.accent) }
                if account != nil {
                    Button("Use UK channels") {
                        do {
                            try useUK()
                            dismiss()
                        } catch {
                            failure = XCError.keychain.localizedDescription
                        }
                    }
                    .buttonStyle(ControlStyle())
                    .accessibilityIdentifier("xc.useUK")
                }
            }
            Button(account == nil ? "Browse channel categories" : "Edit channel list") { submit(action: .categories) }
                .buttonStyle(ControlStyle())
                .accessibilityIdentifier("xc.categories")
        }
        .disabled(busy)
    }

    private func categoryPicker(for account: XCAccount) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button("Back to sign-in") {
                    categoryAccount = nil
                    failure = nil
                }
                .buttonStyle(ControlStyle())
                if busy { ProgressView().tint(Palette.accent) }
            }
            HStack {
                Button("Review order") { reviewingOrder = true }
                    .buttonStyle(ControlStyle())
                    .accessibilityIdentifier("xc.lineup.order")
                Button("Save channel list") { save(account) }
                    .buttonStyle(ControlStyle(primary: true))
                    .disabled(draft?.groups.isEmpty != false)
                    .accessibilityIdentifier("xc.lineup.save")
            }
            TextField("Filter categories", text: $categoryFilter)
                .accessibilityIdentifier("xc.categoryFilter")
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(categories.filter {
                    categoryFilter.isEmpty || $0.name.localizedCaseInsensitiveContains(categoryFilter)
                }) { category in
                    Button(category.name) {
                        failure = nil
                        openGroup(id: category.id, title: category.name, account: account)
                    }
                    .buttonStyle(ControlStyle())
                    .accessibilityIdentifier("xc.category.\(category.id)")
                }
            }
            Button("All channels") {
                failure = nil
                openGroup(id: "", title: "All channels", account: account)
            }
            .buttonStyle(ControlStyle())
            .accessibilityIdentifier("xc.allChannels")
        }
        .disabled(busy)
    }

    private func field<Field: View>(_ title: String, name: String, @ViewBuilder make: () -> Field) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold))
            make()
                #if os(iOS) || os(tvOS)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                #endif
                .accessibilityLabel(title)
                .accessibilityIdentifier(name)
        }
        .disabled(busy)
    }

    private func submit(action: Action) {
        failure = nil
        do {
            var candidate = try XCAccount(portal: portal, username: username, password: password,
                                          userAgent: userAgent)
            if let account, candidate.portal == account.portal, candidate.username == account.username {
                candidate = candidate.selectingCategory(account.categoryID)
            }
            let next: Action = .categories
            if candidate.usesHTTP {
                pending = candidate
                pendingAction = next
                confirmHTTP = true
            } else {
                start(candidate, action: next)
            }
        } catch {
            failure = (error as? XCError)?.localizedDescription ?? XCError.invalidAccount.localizedDescription
        }
    }

    private func start(_ account: XCAccount, action: Action) {
        busy = true
        Task {
            defer { busy = false }
            do {
                if action == .categories {
                    let client = XCClient(account: account)
                    try await client.authenticate()
                    do {
                        showCategories(try await client.categories(), for: account)
                    } catch XCError.noCategories, XCError.http(.categories, 404),
                            XCError.http(.categories, 405), XCError.response(.categories, .unexpectedData),
                            XCError.response(.categories, .empty) {
                        failure = "This provider did not return categories. You can try loading all channels."
                        showCategories([], for: account)
                    }
                    return
                }
                showCategories([], for: account)
            } catch XCError.selectCategory(let available) {
                failure = "The full channel list is too large. Choose a category to load."
                showCategories(available, for: account)
            } catch {
                let message = (error as? XCError)?.localizedDescription ?? "Frequency could not load this source."
                failure = message
                Self.log.notice("XC setup stopped: \(message, privacy: .public)")
            }
        }
    }

    private func showCategories(_ available: [XCChannelCategory], for account: XCAccount) {
        categoryFilter = ""
        categories = available
        categoryAccount = account
        if draft?.matches(account) != true {
            var initial = XCLineup(account: account)
            if let id = account.categoryID, !channelNames.isEmpty {
                let label = available.first(where: { $0.id == id })?.name ?? "Saved category"
                initial.groups = [XCLineup.Group(id: id, name: label, included: nil)]
                initial.order = savedChannels.compactMap { Int($0.id.dropFirst(3)) }
            }
            draft = initial
        }
    }

    private func openGroup(id: String, title: String, account: XCAccount) {
        busy = true
        Task {
            defer { busy = false }
            do {
                let rows = try await XCClient(account: account.selectingCategory(id.isEmpty ? nil : id)).channels()
                for row in rows { channelNames[row.id] = row.name }
                groupChannels = rows
                channelSearch = ""
                group = draft?.groups.first(where: { $0.id == id })
                    ?? XCLineup.Group(id: id, name: title, included: [])
            } catch {
                failure = (error as? LocalizedError)?.errorDescription ?? XCLineupError.invalid.localizedDescription
            }
        }
    }

    private func channelPicker(for group: XCLineup.Group) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button("Back") { self.group = nil }
                    .buttonStyle(ControlStyle())
                Button("Add whole category") {
                    apply(XCLineup.Group(id: group.id, name: group.name, included: nil))
                }
                .buttonStyle(ControlStyle())
                .accessibilityIdentifier("xc.group.all")
            }
            Button("Apply selection") { apply(group) }
                .buttonStyle(ControlStyle(primary: true))
                .accessibilityIdentifier("xc.group.apply")
            if draft?.groups.contains(where: { $0.id == group.id }) == true {
                Button("Remove category") {
                    apply(XCLineup.Group(id: group.id, name: group.name, included: []))
                }
                .buttonStyle(ControlStyle())
            }
            TextField("Filter channels", text: $channelSearch)
                .accessibilityIdentifier("xc.group.filter")
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(groupChannels.filter {
                    channelSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(channelSearch)
                }, id: \.id) { channel in
                    Button {
                        toggle(channel.id)
                    } label: {
                        Label(channel.name, systemImage: group.contains(channel.id) ? "checkmark.circle.fill" : "circle")
                    }
                    .buttonStyle(ControlStyle(selected: group.contains(channel.id)))
                    .accessibilityIdentifier("xc.stream.\(channel.id)")
                }
            }
        }
    }

    private var orderEditor: some View {
        LazyVStack(alignment: .leading, spacing: 9) {
            Button("Back") { reviewingOrder = false }
                .buttonStyle(ControlStyle())
            ForEach(draft?.order ?? [], id: \.self) { id in
                HStack(spacing: 8) {
                    Text(channelNames[id] ?? "Channel \(id)")
                    Spacer()
                    orderButton(id, step: -1)
                    orderButton(id, step: 1)
                    Button { draft?.remove(id) } label: {
                        Image(systemName: "minus.circle").accessibilityLabel("Remove channel")
                    }
                    .buttonStyle(ControlStyle())
                }
            }
        }
    }

    private func orderButton(_ id: Int, step: Int) -> some View {
        Button {
            guard let index = draft?.order.firstIndex(of: id),
                  draft?.order.indices.contains(index + step) == true else { return }
            draft?.order.swapAt(index, index + step)
        } label: {
            Image(systemName: step < 0 ? "arrow.up" : "arrow.down")
                .accessibilityLabel(step < 0 ? "Move up" : "Move down")
        }
        .buttonStyle(ControlStyle())
        .accessibilityIdentifier("xc.order.\(id).\(step)")
    }

    private func toggle(_ id: Int) {
        guard var selection = group else { return }
        if selection.included == nil {
            if selection.excluded.remove(id) == nil { selection.excluded.insert(id) }
        } else if selection.included?.remove(id) == nil {
            selection.included?.insert(id)
        }
        group = selection
    }

    private func apply(_ group: XCLineup.Group) {
        draft?.setGroup(group, streams: groupChannels.map(\.id))
        self.group = nil
        groupChannels = []
    }

    private func save(_ account: XCAccount) {
        guard var draft else { return }
        busy = true
        failure = nil
        Task {
            defer { busy = false }
            do {
                #if !os(tvOS)
                let newer = try await XCSetupFolder.shared.newerSetup(than: draft)
                if newer != nil { throw XCLineupError.newerSetup }
                #endif
                draft.updatedAt = .now
                try await connect(account, draft)
                self.draft = draft
                #if !os(tvOS)
                try await XCSetupFolder.shared.write(draft)
                #endif
                password = ""
                dismiss()
            } catch {
                failure = (error as? LocalizedError)?.errorDescription ?? XCLineupError.invalid.localizedDescription
            }
        }
    }

    private var transferControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(showingTransfer ? "Hide setup sharing" : "Share or import setup") {
                showingTransfer.toggle()
            }
            .buttonStyle(ControlStyle())
            if showingTransfer {
                TextField("Paste a setup code", text: $setupCode)
                    .accessibilityIdentifier("xc.setupCode")
                Button("Import setup code") {
                    do {
                        guard let data = Data(base64Encoded: setupCode.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                            throw XCLineupError.invalid
                        }
                        try importLineup(XCLineup.decode(data))
                    } catch {
                        failure = (error as? LocalizedError)?.errorDescription ?? XCLineupError.invalid.localizedDescription
                    }
                }
                .buttonStyle(ControlStyle())
                #if os(tvOS)
                if let setup = transferableSetup {
                    Button("Show setup code") {
                        setupCode = (try? setup.encoded())?.base64EncodedString() ?? ""
                    }
                    .buttonStyle(ControlStyle())
                }
                #endif
                #if !os(tvOS)
                Button("Import setup file") { fileIntent = .setup; choosingFile = true }
                    .buttonStyle(ControlStyle())
                if let setup = transferableSetup {
                    Button("Export setup file") {
                        exportFile = XCSetupFile(setup)
                        exportingFile = true
                    }
                    .buttonStyle(ControlStyle())
                    if let data = try? setup.encoded(), let text = String(data: data, encoding: .utf8) {
                        ShareLink(item: Data(text.utf8).base64EncodedString()) { Text("Share setup code") }
                            .buttonStyle(ControlStyle())
                    }
                }
                Button("Choose iCloud Drive folder") { fileIntent = .folder; choosingFile = true }
                    .buttonStyle(ControlStyle())
                if folderConnected {
                    Button("Sync setup") { synchronizeFolder() }
                        .buttonStyle(ControlStyle())
                    Button("Disconnect iCloud Drive folder") {
                        Task {
                            await XCSetupFolder.shared.disconnect()
                            folderConnected = false
                        }
                    }
                    .buttonStyle(ControlStyle())
                }
                #endif
            }
        }
        .disabled(busy)
    }

    private var transferableSetup: XCLineup? {
        if let draft, !draft.groups.isEmpty { return draft }
        return lineup
    }

    private func importLineup(_ incoming: XCLineup) throws {
        if let categoryAccount, !incoming.matches(categoryAccount) { throw XCLineupError.differentAccount }
        if account.map({ incoming.matches($0) }) != true { password = "" }
        portal = incoming.portal.absoluteString
        username = incoming.username
        userAgent = incoming.userAgent ?? ""
        draft = incoming
        failure = nil
        setupCode = ""
    }

    #if !os(tvOS)
    private func handleFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            if fileIntent == .folder {
                Task {
                    do {
                        try await XCSetupFolder.shared.setFolder(url)
                        folderConnected = true
                        synchronizeFolder()
                    } catch {
                        failure = error.localizedDescription
                    }
                }
            } else {
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                try importLineup(XCLineup.decode(Data(contentsOf: url, options: .mappedIfSafe)))
            }
        } catch {
            failure = (error as? LocalizedError)?.errorDescription ?? XCLineupError.invalid.localizedDescription
        }
    }

    private func synchronizeFolder() {
        let local = transferableSetup
        Task {
            do {
                if let newer = try await XCSetupFolder.shared.newerSetup(than: local) {
                    try importLineup(newer)
                } else if let local {
                    try await XCSetupFolder.shared.write(local)
                }
            } catch {
                failure = error.localizedDescription
            }
        }
    }
    #endif
}
