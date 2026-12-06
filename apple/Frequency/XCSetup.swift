import SwiftUI

struct XCSetup: View {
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
    @State private var confirmHTTP = false
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("XC sign-in").font(.title.weight(.semibold))
                    Spacer()
                    Button("Done") { dismiss() }
                        .buttonStyle(ControlStyle())
                        .disabled(busy)
                }

                field("Portal URL", name: "xc.portal") { TextField("https://provider.example:443", text: $portal) }
                field("Username", name: "xc.username") { TextField("Username", text: $username) }
                field("Password", name: "xc.password") { SecureField("Password", text: $password) }
                field("User-Agent (optional)", name: "xc.userAgent") {
                    TextField("Provider’s required User-Agent", text: $userAgent)
                }
                if let failure {
                    Text(failure)
                        .foregroundStyle(Palette.muted)
                        .accessibilityIdentifier("xc.error")
                }
                HStack {
                    Button("Sign in", action: submit)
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
                .disabled(busy)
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
                if let pending { start(pending) }
                pending = nil
            }
            .accessibilityIdentifier("xc.confirmHTTP")
            Button("Cancel", role: .cancel) { pending = nil }
        } message: {
            Text("The provider will receive your username and password over an unencrypted connection.")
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
            let candidate = try XCAccount(portal: portal, username: username, password: password,
                                          userAgent: userAgent)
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
                try await connect(account)
                password = ""
                dismiss()
            } catch {
                failure = (error as? XCError)?.localizedDescription ?? "Frequency could not load this source."
            }
        }
    }
}
