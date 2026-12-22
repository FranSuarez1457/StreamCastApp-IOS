import Foundation

/// Estado compartido para la pantalla Perfil (Mi Lista, Vistos y listas personalizadas vía ContenedorDependencias).
@MainActor
final class EstadoPerfil: ObservableObject {
    static let compartido = EstadoPerfil()

    @Published var listaGuardados: [ElementoMedia] = []
    @Published var listaVistos: [ElementoMedia] = []
    @Published var listasUsuario: [RegistroListaUsuario] = []
    @Published var estaCargando = false

    /**
     * Inicializador privado para garantizar el patrón singleton en EstadoPerfil.
     */
    private init() {}

    /**
     * Carga en paralelo desde Supabase favoritos, vistos, listas personalizadas y perfil/Real-Debrid del usuario.
     */
    func cargarTodo() async {
        let deps = ContenedorDependencias.compartido
        guard deps.comprobarSesionActiva.ejecutar() else {
            reiniciarPorCambioCuenta()
            return
        }
        estaCargando = true
        async let tareaFavoritos: [ElementoMedia]? = try? deps.obtenerFavoritos.ejecutar()
        async let tareaVistos: [ElementoMedia]? = try? deps.obtenerVistos.ejecutar()
        async let tareaListas: [RegistroListaUsuario]? = try? deps.obtenerListasUsuario.ejecutar()
        await ClienteSupabase.compartido.actualizarPerfilUsuario()

        let (favoritos, vistos, listas) = await (tareaFavoritos, tareaVistos, tareaListas)
        if let favoritos { self.listaGuardados = favoritos }
        if let vistos { self.listaVistos = vistos }
        if let listas { self.listasUsuario = listas }
        estaCargando = false
    }

    /**
     * Limpia las colecciones en memoria del perfil al cerrar sesión o cambiar de cuenta.
     */
    func reiniciarPorCambioCuenta() {
        listaGuardados = []
        listaVistos = []
        listasUsuario = []
        estaCargando = false
    }
}
