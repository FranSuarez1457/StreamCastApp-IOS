import Foundation

/// Fachada observable de Supabase que expone el estado de sesión y delega cada tabla en su FuenteDatos*Supabase dedicada.
@MainActor
final class ClienteSupabase: ObservableObject {
    static let compartido = ClienteSupabase()

    @Published private(set) var sesionIniciada: Bool = false
    @Published private(set) var usuarioActual: PerfilUsuario? = nil
    @Published var claveRealDebrid: String? = nil
    @Published private(set) var perfilesCuenta: [PerfilCuenta] = []
    @Published private(set) var perfilActivo: PerfilCuenta? = nil
    @Published var mostrarSelectorPerfilInicial: Bool = false

    let almacen = AlmacenSesion()
    private lazy var http = EjecutorHttpSupabase(almacen: almacen) { [weak self] in
        self?.cerrarSesion()
    }
    lazy var fuenteAutenticacion = FuenteDatosAutenticacionSupabase(http: http, almacen: almacen)
    lazy var fuenteRealDebrid = FuenteDatosRealDebridSupabase(http: http, almacen: almacen)
    lazy var fuenteFavoritos = FuenteDatosFavoritosSupabase(http: http, almacen: almacen)
    lazy var fuenteVistos = FuenteDatosVistosSupabase(http: http, almacen: almacen)
    lazy var fuenteContinuarViendo = FuenteDatosContinuarViendoSupabase(http: http, almacen: almacen)
    lazy var fuenteListas = FuenteDatosListasSupabase(http: http, almacen: almacen)
    lazy var fuentePerfilesCuenta = FuenteDatosPerfilesCuentaSupabase(http: http, almacen: almacen)
    lazy var fuenteStreamsPersonalizados = FuenteDatosStreamsPersonalizadosSupabase(http: http)

    /**
     * Devuelve el token JWT de acceso guardado actualmente en Keychain.
     *
     * @return Token JWT vigente o nil si no hay sesión.
     */
    var tokenAcceso: String? { almacen.tokenAcceso }

    /**
     * Devuelve el identificador único del usuario autenticado actualmente.
     *
     * @return UUID del usuario en Supabase o nil si no hay sesión iniciada.
     */
    var idUsuario: String? { almacen.idUsuario }

    /**
     * Inicializa el singleton ClienteSupabase restaurando cualquier sesión guardada localmente en Keychain.
     */
    private init() {
        if let perfil = almacen.cargarPerfilGuardado() {
            usuarioActual = perfil
            claveRealDebrid = almacen.claveRealDebrid
            perfilActivo = almacen.cargarPerfilActivoGuardado()
            sesionIniciada = true
        }
    }

    /**
     * Cierra la sesión activa eliminando tokens de Keychain, perfil, clave Real-Debrid y limpiando el estado de pantallas.
     */
    func cerrarSesion() {
        http.cancelarRefrescoPendiente()
        almacen.limpiarSesion()
        sesionIniciada = false
        usuarioActual = nil
        claveRealDebrid = nil
        perfilesCuenta = []
        perfilActivo = nil
        mostrarSelectorPerfilInicial = false
        EstadoInicio.compartido.reiniciarPorCambioCuenta()
        EstadoPerfil.compartido.reiniciarPorCambioCuenta()
    }

    func sincronizarPerfilesCuenta(mostrarSelector: Bool = false) async {
        guard sesionIniciada else {
            perfilesCuenta = []
            perfilActivo = nil
            mostrarSelectorPerfilInicial = false
            return
        }
        var lista = (try? await fuentePerfilesCuenta.obtenerPerfiles()) ?? []
        if lista.isEmpty {
            let nombreDefecto = usuarioActual?.nombreUsuario ?? usuarioActual?.nombre ?? "Principal"
            if let creado = try? await fuentePerfilesCuenta.crearPerfil(nombre: nombreDefecto) {
                lista = [creado]
            }
        }
        perfilesCuenta = lista
        if let primero = lista.first {
            let actual = lista.first(where: { $0.id == almacen.idPerfilActivo }) ?? primero
            almacen.guardarPerfilActivo(actual)
            perfilActivo = actual
            if mostrarSelector {
                mostrarSelectorPerfilInicial = true
            }
        }
    }

    func seleccionarPerfilActivo(_ perfil: PerfilCuenta) {
        almacen.guardarPerfilActivo(perfil)
        perfilActivo = perfil
        mostrarSelectorPerfilInicial = false
        EstadoInicio.compartido.reiniciarPorCambioCuenta()
        EstadoPerfil.compartido.reiniciarPorCambioCuenta()
        Task {
            await EstadoInicio.compartido.cargarSiEsNecesario(forzar: true)
            await EstadoPerfil.compartido.cargarTodo()
        }
    }

    func crearPerfilCuenta(nombre: String, colorAvatar: String, esInfantil: Bool) async throws -> PerfilCuenta {
        let creado = try await fuentePerfilesCuenta.crearPerfil(nombre: nombre, colorAvatar: colorAvatar, esInfantil: esInfantil)
        await sincronizarPerfilesCuenta(mostrarSelector: false)
        return creado
    }

    func actualizarPerfilCuenta(idPerfil: String, nombre: String, colorAvatar: String, esInfantil: Bool) async throws {
        try await fuentePerfilesCuenta.actualizarPerfil(idPerfil: idPerfil, nombre: nombre, colorAvatar: colorAvatar, esInfantil: esInfantil)
        await sincronizarPerfilesCuenta(mostrarSelector: false)
    }

    func eliminarPerfilCuenta(idPerfil: String) async throws {
        try await fuentePerfilesCuenta.eliminarPerfil(idPerfil: idPerfil)
        await sincronizarPerfilesCuenta(mostrarSelector: false)
    }

    /**
     * Inicia sesión mediante correo y contraseña y actualiza el estado observable de sesión.
     *
     * @param correo Correo electrónico de la cuenta.
     * @param contrasena Contraseña del usuario.
     * @return Perfil PerfilUsuario autenticado.
     * @throws Error si fallan las credenciales o la conexión.
     */
    func iniciarSesion(correo: String, contrasena: String) async throws -> PerfilUsuario {
        EstadoInicio.compartido.reiniciarPorCambioCuenta()
        EstadoPerfil.compartido.reiniciarPorCambioCuenta()
        let perfil = try await fuenteAutenticacion.iniciarSesion(correo: correo, contrasena: contrasena)
        self.usuarioActual = perfil
        self.claveRealDebrid = nil
        self.sesionIniciada = true
        await actualizarPerfilUsuario()
        return self.usuarioActual ?? perfil
    }

    /**
     * Registra un nuevo usuario y actualiza el estado observable de sesión.
     *
     * @param correo Correo electrónico de registro.
     * @param contrasena Contraseña elegida.
     * @param nombreCompleto Nombre completo visible.
     * @param nombreUsuario Alias único de usuario.
     * @return Perfil PerfilUsuario creado y autenticado.
     * @throws Error si el alias existe o falla el registro.
     */
    func registrarse(correo: String, contrasena: String, nombreCompleto: String, nombreUsuario: String) async throws -> PerfilUsuario {
        EstadoInicio.compartido.reiniciarPorCambioCuenta()
        EstadoPerfil.compartido.reiniciarPorCambioCuenta()
        let perfil = try await fuenteAutenticacion.registrarse(correo: correo, contrasena: contrasena, nombreCompleto: nombreCompleto, nombreUsuario: nombreUsuario)
        self.usuarioActual = perfil
        self.claveRealDebrid = nil
        self.sesionIniciada = true
        return perfil
    }

    /**
     * Sincroniza desde Supabase el perfil completo y la clave Real-Debrid del usuario actual.
     */
    func actualizarPerfilUsuario() async {
        let (perfil, claveRd) = await fuenteAutenticacion.obtenerPerfil(perfilRespaldo: usuarioActual)
        if let perfil { self.usuarioActual = perfil }
        self.claveRealDebrid = claveRd
    }

    /**
     * Descarga y sincroniza la clave API de Real-Debrid del usuario actual.
     *
     * @return Clave de Real-Debrid o nil si no está configurada.
     * @throws Error si falla la consulta HTTP.
     */
    @discardableResult
    func obtenerClaveRealDebrid() async throws -> String? {
        let clave = try await fuenteRealDebrid.obtenerClaveRealDebrid()
        self.claveRealDebrid = clave
        return clave
    }

    /**
     * Guarda una nueva API Key de Real-Debrid en Supabase y actualiza el estado publicado.
     *
     * @param clave Token API de Real-Debrid introducido por el usuario.
     * @throws Error si falla la actualización en Supabase.
     */
    func guardarClaveRealDebrid(_ clave: String) async throws {
        self.claveRealDebrid = try await fuenteRealDebrid.guardarClaveRealDebrid(clave)
    }

    /**
     * Obtiene la lista de favoritos ("Mi Lista") del usuario actual.
     *
     * @return Arreglo de ElementoMedia favoritos.
     * @throws Error si falla la consulta.
     */
    func obtenerFavoritos() async throws -> [ElementoMedia] {
        try await fuenteFavoritos.obtenerFavoritos()
    }

    /**
     * Añade o actualiza un título en favoritos ("Mi Lista").
     *
     * @param elemento Película o serie ElementoMedia a guardar.
     * @throws Error si falla la escritura.
     */
    func agregarFavorito(_ elemento: ElementoMedia) async throws {
        try await fuenteFavoritos.agregarFavorito(elemento)
    }

    /**
     * Elimina un título de favoritos ("Mi Lista").
     *
     * @param idMedio Identificador o link del título.
     * @param titulo Título opcional para coincidencia adicional.
     * @throws Error si falla la eliminación.
     */
    func eliminarFavorito(idMedio: String, titulo: String? = nil) async throws {
        try await fuenteFavoritos.eliminarFavorito(idMedio: idMedio, titulo: titulo)
    }

    /**
     * Obtiene el historial de títulos vistos del usuario actual.
     *
     * @return Arreglo de ElementoMedia vistos.
     * @throws Error si falla de forma irrecuperable.
     */
    func obtenerVistos() async throws -> [ElementoMedia] {
        try await fuenteVistos.obtenerVistos()
    }

    /**
     * Marca un título como visto en Supabase y en caché local.
     *
     * @param elemento Película o serie ElementoMedia vista.
     * @throws Error si falla la escritura.
     */
    func agregarVisto(_ elemento: ElementoMedia) async throws {
        try await fuenteVistos.agregarVisto(elemento)
    }

    /**
     * Retira un título del historial de vistos en Supabase y en caché local.
     *
     * @param idMedio Identificador o link del contenido.
     * @param titulo Título opcional para coincidencia adicional.
     * @throws Error si falla la eliminación.
     */
    func eliminarVisto(idMedio: String, titulo: String? = nil) async throws {
        try await fuenteVistos.eliminarVisto(idMedio: idMedio, titulo: titulo)
    }

    /**
     * Obtiene los registros de Continuar viendo de la cuenta activa.
     *
     * @return Arreglo de RegistroContinuarViendo remotos.
     * @throws Error si falla la consulta.
     */
    func obtenerContinuarViendo() async throws -> [RegistroContinuarViendo] {
        try await fuenteContinuarViendo.obtenerContinuarViendo()
    }

    /**
     * Guarda o actualiza un registro de progreso en Continuar viendo.
     *
     * @param registro Registro RegistroContinuarViendo con posición y duración.
     * @throws Error si falla la escritura.
     */
    func guardarContinuarViendo(_ registro: RegistroContinuarViendo) async throws {
        try await fuenteContinuarViendo.guardarContinuarViendo(registro)
    }

    /**
     * Elimina un título de Continuar viendo en Supabase.
     *
     * @param idMedio Identificador del contenido a retirar.
     * @throws Error si falla la eliminación.
     */
    func eliminarContinuarViendo(idMedio: String) async throws {
        try await fuenteContinuarViendo.eliminarContinuarViendo(idMedio: idMedio)
    }

    /**
     * Obtiene las listas personalizadas del usuario autenticado.
     *
     * @return Arreglo de RegistroListaUsuario con su conteo de elementos.
     * @throws Error si falla la consulta.
     */
    func obtenerListasUsuario() async throws -> [RegistroListaUsuario] {
        try await fuenteListas.obtenerListasUsuario()
    }

    /**
     * Crea una nueva lista personalizada pública.
     *
     * @param nombre Nombre de la lista.
     * @param descripcion Descripción breve.
     * @return Registro RegistroListaUsuario creado.
     * @throws Error si falla la creación.
     */
    func crearListaUsuario(nombre: String, descripcion: String) async throws -> RegistroListaUsuario {
        try await fuenteListas.crearListaUsuario(nombre: nombre, descripcion: descripcion)
    }

    /**
     * Elimina permanentemente una lista personalizada propia.
     *
     * @param idLista Identificador de la lista a borrar.
     * @throws Error si falla el borrado.
     */
    func eliminarListaUsuario(idLista: String) async throws {
        try await fuenteListas.eliminarListaUsuario(idLista: idLista)
    }

    /**
     * Obtiene los elementos multimedia contenidos en una lista personalizada.
     *
     * @param idLista Identificador de la lista.
     * @return Arreglo de ElementoMedia incluidos en la lista.
     * @throws Error si falla la consulta.
     */
    func obtenerElementosLista(idLista: String) async throws -> [ElementoMedia] {
        try await fuenteListas.obtenerElementosLista(idLista: idLista, sesionIniciada: sesionIniciada)
    }

    /**
     * Añade una película o serie a una lista personalizada.
     *
     * @param idLista Identificador de la lista destino.
     * @param elemento Elemento ElementoMedia a añadir.
     * @throws Error si falla la escritura.
     */
    func agregarMedioALista(idLista: String, elemento: ElementoMedia) async throws {
        try await fuenteListas.agregarMedioALista(idLista: idLista, elemento: elemento)
    }

    /**
     * Quita una película o serie de una lista personalizada.
     *
     * @param idLista Identificador de la lista origen.
     * @param idMedio Identificador del título a retirar.
     * @throws Error si falla la eliminación.
     */
    func eliminarMedioDeLista(idLista: String, idMedio: String) async throws {
        try await fuenteListas.eliminarMedioDeLista(idLista: idLista, idMedio: idMedio)
    }

    /**
     * Busca una lista pública compartida por código compartible o ID.
     *
     * @param codigoOId Código compartible (por ejemplo, "LST-1A2B3C") o UUID.
     * @return Registro RegistroListaUsuario encontrado o nil.
     * @throws Error si falla la consulta.
     */
    func obtenerListaCompartida(codigoOId: String) async throws -> RegistroListaUsuario? {
        try await fuenteListas.obtenerListaCompartida(codigoOId: codigoOId, sesionIniciada: sesionIniciada)
    }

    /**
     * Consulta los streams privados activos de la tabla custom_streams.
     *
     * @param idImdb Identificador IMDb opcional.
     * @param idTmdb Identificador TMDB opcional.
     * @param tipoMedio Tipo de medio ("movie" o "serie").
     * @param temporada Número de temporada opcional.
     * @param episodio Número de episodio opcional.
     * @return Arreglo de RegistroStreamPropio encontrados.
     * @throws Error si falla la consulta.
     */
    func obtenerStreamsPropios(
        idImdb: String?,
        idTmdb: Int?,
        tipoMedio: String,
        temporada: Int?,
        episodio: Int?
    ) async throws -> [RegistroStreamPropio] {
        try await fuenteStreamsPersonalizados.obtenerStreamsPropios(
            idImdb: idImdb,
            idTmdb: idTmdb,
            tipoMedio: tipoMedio,
            temporada: temporada,
            episodio: episodio
        )
    }
}
