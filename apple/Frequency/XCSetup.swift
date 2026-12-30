import SwiftUI
import OSLog
#if !os(tvOS)
import UniformTypeIdentifiers
#endif

struct XCSetup: View {
    private static let log = Logger(subsystem: "wtf.frequency", category: "XC")
    private struct CategoryExpansion: Equatable {
        let id: String
        private let attempt = UUID()
    }

    private enum CheckState: String {
        case off = "Disabled"
        case mixed = "Partly enabled"
        case on = "Enabled"

        var icon: String {
            switch self {
            case .off: "square"
            case .mixed: "minus.square.fill"
            case .on: "checkmark.square.fill"
            }
        }
    }
    let account: XCAccount?
    let lineup: XCLineup?
    let savedChannels: [Channel]
    let connect: (XCAccount, XCLineup) async throws -> Void
    let signOut: () throws -> Void
    let providerOnly: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var portal = ""
    @State private var username = ""
    @State private var password = ""
    @State private var userAgent = ""
    @State private var failure: String?
    @State private var pending: XCAccount?
    @State private var categoryAccount: XCAccount?
    @State private var categories: [XCChannelCategory] = []
    @State private var categoryFilter = ""
    @State private var confirmHTTP = false
    @State private var busy = false
    @State private var draft: XCLineup?
    @State private var expansion: CategoryExpansion?
    @State private var expandedChannels: [XCChannel]?
    @State private var expansionError: String?
    @State private var enabledOnly = false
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

    @State private var demandSettings = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(categoryAccount == nil ? "XC sign-in" : "Choose channels")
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
                if let categoryAccount {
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
        .sheet(isPresented: $demandSettings) {
            if let account { OnDemandView(account: account, setup: true).id(account.cacheKey) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let categoryAccount {
                lineupActions(for: categoryAccount)
            }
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
            #if os(macOS) && DEBUG
            if account == nil, let file = XCLocalProvider.file { loadLocalProvider(file) }
            #endif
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
                if let pending { start(pending) }
                pending = nil
            }
            .accessibilityIdentifier("xc.confirmHTTP")
            Button("Cancel", role: .cancel) { pending = nil }
        } message: {
            Text("The provider will receive your username and password over an unencrypted connection.")
        }
    }

    #if os(macOS) && DEBUG
    private func loadLocalProvider(_ file: URL) {
        do {
            let source = try JSONDecoder().decode(XCLocalProvider.self, from: Data(contentsOf: file))
            portal = source.portal
            username = source.username
            userAgent = source.userAgent ?? ""
            password = ""
            draft = nil
            failure = nil
        } catch {
            failure = "Check portal, username and optional userAgent in apple/provider.local.json."
        }
    }
    #endif

    private var signInFields: some View {
        VStack(alignment: .leading, spacing: 16) {
            #if os(macOS) && DEBUG
            if account != nil, let file = XCLocalProvider.file {
                Button("Load local provider") { loadLocalProvider(file) }
                    .buttonStyle(ControlStyle())
            }
            #endif
            field("Portal URL", name: "xc.portal") { TextField("https://provider.example:443", text: $portal) }
            field("Username", name: "xc.username") { TextField("Username", text: $username) }
            field("Password", name: "xc.password") { SecureField("Password", text: $password) }
            field("User-Agent (optional)", name: "xc.userAgent") {
                TextField(XCAccount.defaultUserAgent, text: $userAgent)
            }
            HStack {
                Button("Sign in") { submit() }
                    .buttonStyle(ControlStyle(primary: true))
                    .accessibilityIdentifier("xc.submit")
                if busy { ProgressView().tint(Palette.accent) }
                if account != nil {
                    Button(providerOnly ? "Sign out" : "Use UK channels") {
                        do {
                            try signOut()
                            dismiss()
                        } catch {
                            failure = XCError.keychain.localizedDescription
                        }
                    }
                    .buttonStyle(ControlStyle())
                    .accessibilityIdentifier("xc.useUK")
                }
            }
            Button(account == nil ? "Browse channel categories" : "Edit channel list") { submit() }
                .buttonStyle(ControlStyle())
                .accessibilityIdentifier("xc.categories")
            if account != nil {
                Button("On Demand categories") { demandSettings = true }
                    .buttonStyle(ControlStyle()).accessibilityIdentifier("xc.demand")
            }
        }
        .disabled(busy)
    }

    private func lineupActions(for account: XCAccount) -> some View {
        HStack {
            Button("Save channel list") { save(account) }
                .buttonStyle(ControlStyle(primary: true))
                .accessibilityIdentifier("xc.lineup.save")
            if busy { ProgressView().tint(Palette.accent) }
        }
        .disabled(busy || draft?.groups.isEmpty != false)
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Palette.background)
    }

    private func categoryPicker(for account: XCAccount) -> some View {
        let selected = Dictionary(uniqueKeysWithValues: (draft?.groups ?? []).map { ($0.id, $0) })
        let availableIDs = Set(categories.map(\.id))
        let choices = categories.map { ($0.id, $0.name) }
            + (draft?.groups ?? []).filter { !$0.id.isEmpty && !availableIDs.contains($0.id) }.map { ($0.id, $0.name) }
            + [("", "All channels")]
        return VStack(alignment: .leading, spacing: 12) {
            Button("Back to sign-in") {
                categoryAccount = nil
                collapseCategory()
                failure = nil
            }
            .buttonStyle(ControlStyle())
            HStack {
                TextField("Filter categories", text: $categoryFilter)
                    .accessibilityIdentifier("xc.categoryFilter")
                Button("Enabled only") { enabledOnly.toggle() }
                    .buttonStyle(ControlStyle(selected: enabledOnly))
                    .accessibilityAddTraits(enabledOnly ? .isSelected : [])
            }
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(choices.filter { id, name in
                    (!enabledOnly || selected[id] != nil)
                        && (categoryFilter.isEmpty || name.localizedCaseInsensitiveContains(categoryFilter))
                }, id: \.0) { id, name in
                    categoryRow(id: id, name: name, selection: selected[id])
                    if expansion?.id == id {
                        expandedRows(id: id, name: name, selection: selected[id])
                    }
                }
            }
        }
        .disabled(busy)
        .task(id: expansion) {
            guard let expansion else { return }
            await loadCategory(expansion, account: account)
        }
    }

    private func categoryRow(id: String, name: String, selection: XCLineup.Group?) -> some View {
        let expanded = expansion?.id == id
        let check: CheckState = if let selection {
            selection.included == nil && selection.excluded.isEmpty ? .on : .mixed
        } else {
            .off
        }
        return HStack(spacing: 8) {
            Button {
                let included: Set<Int>? = check == .on ? [] : nil
                draft?.setGroup(.init(id: id, name: name, included: included))
            } label: {
                Image(systemName: check.icon)
                    .foregroundStyle(check == .off ? Palette.muted : Palette.accent)
            }
            .buttonStyle(ControlStyle())
            .accessibilityLabel(name)
            .accessibilityValue(check.rawValue)
            .accessibilityIdentifier("xc.category.check.\(id)")

            Button {
                collapseCategory()
                if !expanded { expansion = CategoryExpansion(id: id) }
            } label: {
                HStack {
                    Text(name)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .foregroundStyle(Palette.muted)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(ControlStyle())
            .accessibilityLabel(name)
            .accessibilityValue(expanded ? "Expanded" : "Collapsed")
            .accessibilityIdentifier(id.isEmpty ? "xc.allChannels" : "xc.category.\(id)")
        }
    }

    @ViewBuilder
    private func expandedRows(id: String, name: String, selection: XCLineup.Group?) -> some View {
        if let expansionError {
            Text(expansionError)
                .foregroundStyle(Palette.muted)
                .padding(.leading, 24)
            Button("Retry") {
                collapseCategory()
                expansion = CategoryExpansion(id: id)
            }
            .buttonStyle(ControlStyle())
            .padding(.leading, 24)
        } else if let expandedChannels {
            TextField("Filter channels", text: $channelSearch)
                .accessibilityIdentifier("xc.group.filter")
                .padding(.leading, 24)
            ForEach(expandedChannels.filter {
                channelSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(channelSearch)
            }, id: \.id) { channel in
                let checked = selection?.contains(channel.id) == true
                Button {
                    var group = selection ?? .init(id: id, name: name, included: [])
                    if group.included == nil {
                        if checked { group.excluded.insert(channel.id) }
                        else { group.excluded.remove(channel.id) }
                    } else if checked {
                        group.included?.remove(channel.id)
                    } else {
                        group.included?.insert(channel.id)
                    }
                    draft?.setGroup(group)
                } label: {
                    HStack {
                        Image(systemName: (checked ? CheckState.on : CheckState.off).icon)
                            .foregroundStyle(checked ? Palette.accent : Palette.muted)
                            .accessibilityHidden(true)
                        Text(channel.name)
                            .multilineTextAlignment(.leading)
                        Spacer()
                    }
                }
                .buttonStyle(ControlStyle(selected: checked))
                .accessibilityValue(checked ? CheckState.on.rawValue : CheckState.off.rawValue)
                .accessibilityIdentifier("xc.stream.\(channel.id)")
                .padding(.leading, 24)
            }
        } else {
            ProgressView("Loading channels")
                .tint(Palette.accent)
                .padding(.leading, 24)
        }
    }

    private func collapseCategory() {
        expansion = nil
        expandedChannels = nil
        expansionError = nil
        channelSearch = ""
    }

    private func loadCategory(_ request: CategoryExpansion, account: XCAccount) async {
        guard expandedChannels == nil else { return }
        do {
            let client = XCClient(account: account.selectingCategory(request.id.isEmpty ? nil : request.id))
            let channels = try await client.channels()
            guard !Task.isCancelled, expansion == request else { return }
            expandedChannels = channels
        } catch {
            guard !Task.isCancelled, expansion == request else { return }
            expansionError = error.localizedDescription
        }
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

    private func submit() {
        failure = nil
        do {
            var candidate = try XCAccount(portal: portal, username: username, password: password,
                                          userAgent: userAgent)
            if let account, candidate.portal == account.portal, candidate.username == account.username {
                candidate = candidate.selectingCategory(account.categoryID)
            }
            if candidate.usesHTTP {
                pending = candidate
                confirmHTTP = true
            } else {
                start(candidate)
            }
        } catch {
            failure = (error as? XCError)?.localizedDescription ?? XCError.invalidAccount.localizedDescription
        }
    }

    private func start(_ account: XCAccount) {
        busy = true
        Task {
            defer { busy = false }
            do {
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
            } catch {
                let message = (error as? XCError)?.localizedDescription ?? "Frequency could not load this source."
                failure = message
                Self.log.notice("XC setup stopped: \(message, privacy: .public)")
            }
        }
    }

    private func showCategories(_ available: [XCChannelCategory], for account: XCAccount) {
        collapseCategory()
        categoryFilter = ""
        enabledOnly = false
        categories = available
        categoryAccount = account
        if draft?.matches(account) != true {
            var initial = XCLineup(account: account)
            if let saved = self.account, initial.matches(saved) {
                initial.restoreSelection(from: savedChannels, categories: available, legacyCategoryID: saved.categoryID)
            }
            draft = initial
        } else {
            draft?.updateAccountMetadata(from: account)
        }
    }

    private func save(_ account: XCAccount) {
        guard var draft else { return }
        draft.updateAccountMetadata(from: account)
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
        if let categoryAccount {
            self.categoryAccount = try incoming.applyingAccountMetadata(to: categoryAccount)
            collapseCategory()
        }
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
