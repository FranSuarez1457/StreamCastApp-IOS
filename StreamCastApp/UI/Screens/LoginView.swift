import SwiftUI

struct LoginView: View {
    @EnvironmentObject var supabase: SupabaseClient

    @State private var isRegisterMode = false
    @State private var fullName = ""
    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage: String? = nil

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.darkBackground, Color(hex: 0x160E2B), Color.darkBackground],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 28) {
                    VStack(spacing: 12) {
                        Image("app_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 96, height: 96)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
                            )
                            .shadow(color: Color.primaryAccent.opacity(0.45), radius: 16, y: 6)
                        Text("StreamCast")
                            .font(.largeTitle.bold())
                            .foregroundStyle(Color.textPrimary)
                        Text("Tu cine y series en cualquier pantalla")
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                    }
                    .padding(.top, 40)

                    VStack(spacing: 16) {
                        Text(isRegisterMode ? "Crear Cuenta" : "Iniciar Sesión")
                            .font(.title3.bold())
                            .foregroundStyle(Color.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if isRegisterMode {
                            AuthTextField(title: "Nombre completo", text: $fullName, icon: "person")
                            AuthTextField(title: "Nombre de usuario", text: $username, icon: "at")
                                .textInputAutocapitalization(.never)
                        }

                        AuthTextField(title: "Correo electrónico", text: $email, icon: "envelope")
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)

                        AuthSecureField(title: "Contraseña", text: $password)

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(Color.secondaryAccent)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button {
                            Task { await submit() }
                        } label: {
                            HStack {
                                if isLoading {
                                    ProgressView().tint(.white)
                                } else {
                                    Text(isRegisterMode ? "Registrarse" : "Entrar")
                                        .font(.headline.bold())
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(
                                    colors: [Color.primaryAccent, Color.primaryAccentBright],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .disabled(isLoading)

                        Button {
                            withAnimation {
                                isRegisterMode.toggle()
                                errorMessage = nil
                            }
                        } label: {
                            Text(isRegisterMode ? "¿Ya tienes cuenta? Inicia sesión" : "¿No tienes cuenta? Regístrate")
                                .font(.subheadline)
                                .foregroundStyle(Color.primaryAccentGlow)
                        }
                        .padding(.top, 4)
                    }
                    .padding(22)
                    .amethystCard(cornerRadius: 18)
                    .padding(.horizontal, 20)
                }
            }
        }
    }

    /**
     * Valida los campos del formulario y ejecuta el inicio de sesión o el registro contra Supabase Auth.
     */
    private func submit() async {
        errorMessage = nil
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmail.isEmpty, !password.isEmpty else {
            errorMessage = "Introduce correo y contraseña."
            return
        }
        if isRegisterMode && (fullName.trimmingCharacters(in: .whitespaces).isEmpty || username.trimmingCharacters(in: .whitespaces).isEmpty) {
            errorMessage = "Completa nombre y nombre de usuario."
            return
        }

        isLoading = true
        do {
            if isRegisterMode {
                _ = try await supabase.signUp(email: cleanEmail, password: password, fullName: fullName, username: username)
            } else {
                _ = try await supabase.signIn(email: cleanEmail, password: password)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

private struct AuthTextField: View {
    let title: String
    @Binding var text: String
    let icon: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(Color.textSecondary)
                .frame(width: 20)
            TextField(title, text: $text)
                .foregroundStyle(Color.textPrimary)
                .autocorrectionDisabled()
        }
        .padding(12)
        .background(Color.darkSurface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct AuthSecureField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock")
                .foregroundStyle(Color.textSecondary)
                .frame(width: 20)
            SecureField(title, text: $text)
                .foregroundStyle(Color.textPrimary)
        }
        .padding(12)
        .background(Color.darkSurface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
