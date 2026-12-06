import SwiftUI
import OSLog

struct XCSetup: View {
    private static let log = Logger(subsystem: "wtf.frequency", category: "XC")
    private enum Action { case signIn, categories }
    let account: XCAccount?
    let connect: (XCAccount) async throws -> Void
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(categoryAccount == nil ? "XC sign-in" : "Choose a channel category")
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
        }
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
            Button("Browse channel categories") { submit(action: .categories) }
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
            TextField("Filter categories", text: $categoryFilter)
                .accessibilityIdentifier("xc.categoryFilter")
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(categories.filter {
                    categoryFilter.isEmpty || $0.name.localizedCaseInsensitiveContains(categoryFilter)
                }) { category in
                    Button(category.name) {
                        failure = nil
                        start(account.selectingCategory(category.id), action: .signIn)
                    }
                    .buttonStyle(ControlStyle())
                    .accessibilityIdentifier("xc.category.\(category.id)")
                }
            }
            Button("All channels") {
                failure = nil
                start(account.selectingCategory(nil), action: .signIn)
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
            let next: Action = action == .signIn && candidate.categoryID == nil ? .categories : action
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
                try await connect(account)
                password = ""
                dismiss()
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
    }
}
