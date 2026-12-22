import Foundation

/// Alias de compatibilidad hacia RepositorioContinuarViendo.
typealias RepositorioMultimedia = RepositorioContinuarViendo

/// Repositorio híbrido que coordina FuenteDatosLocalMedia (SQLite por cuenta) y ClienteSupabase para progreso y reanudación.
@MainActor
final class RepositorioContinuarViendo {
    static let compartido = RepositorioContinuarViendo()

    private let supabase: ClienteSupabase
    private let local: FuenteDatosLocalMedia

    /**
     * Inicializa el repositorio de progreso inyectando el cliente Supabase y la fuente local SQLite.
     *
     * @param supabase Instancia ClienteSupabase.
     * @param local Instancia FuenteDatosLocalMedia.
     */
    init(supabase: ClienteSupabase = .compartido, local: FuenteDatosLocalMedia = .compartido) {
        self.supabase = supabase
        self.local = local
    }

    /**
     * Guarda el progreso detallado de reproducción vinculado exclusivamente a la cuenta activa, en SQLite y en Supabase.
     *
     * @param idMedio Identificador del contenido multimedia.
     * @param titulo Título visible del contenido reproducido.
     * @param urlPoster URL del póster o imagen representativa.
     * @param urlVideo URL del stream reproducido.
     * @param tipoMedio Tipo de medio ("movie" o "serie").
     * @param posicionMs Posición actual de reproducción en milisegundos.
     * @param duracionMs Duración total del vídeo en milisegundos.
     * @param temporada Número de temporada opcional (para series).
     * @param episodio Número de episodio opcional (para series).
     */
    func guardarProgresoDetallado(
        idMedio: String,
        titulo: String,
        urlPoster: String,
        urlVideo: String,
        tipoMedio: String,
        posicionMs: Int64,
        duracionMs: Int64,
        temporada: Int? = nil,
        episodio: Int? = nil
    ) async {
        guard let uid = supabase.idUsuario, !uid.isEmpty else { return }

        let ahora = Int64(Date().timeIntervalSince1970 * 1000)
        let minuto = Int(posicionMs / 60_000)
        let tipoNormalizado = ElementoMedia.normalizarTipoMedio(tipoMedio)
        let posterNormalizado = ElementoMedia.normalizarUrlPoster(urlPoster) ?? ""

        var entidad = local.obtenerMedio(porId: idMedio, para: uid) ?? EntidadMedia(idMedio: idMedio)
        entidad.titulo = titulo
        entidad.urlPoster = posterNormalizado
        entidad.urlVideo = urlVideo
        entidad.tipo = tipoNormalizado
        entidad.posicionActualMs = posicionMs
        entidad.duracionMs = duracionMs
        entidad.minutoActual = minuto
        entidad.temporada = temporada
        entidad.episodio = episodio
        entidad.estaVisto = false
        entidad.marcaTiempoUltimoVisto = ahora
        local.guardarMedio(entidad, para: uid)

        let registro = RegistroContinuarViendo(
            idMedio: idMedio,
            titulo: titulo,
            urlPoster: posterNormalizado,
            urlVideo: urlVideo,
            tipoMedio: tipoNormalizado,
            posicionActualMs: posicionMs,
            duracionMs: duracionMs,
            minutoActual: minuto,
            temporada: temporada,
            episodio: episodio,
            marcaTiempoUltimoVisto: ahora
        )
        do {
            try await supabase.guardarContinuarViendo(registro)
        } catch {
            print("[RepositorioContinuarViendo] Error guardando progreso en Supabase: \(error.localizedDescription)")
        }
    }

    /**
     * Elimina un título de la sección Continuar viendo de la cuenta activa tanto en SQLite como en Supabase.
     *
     * @param idMedio Identificador del contenido a retirar.
     */
    func quitarDeContinuarViendo(idMedio: String) async {
        guard let uid = supabase.idUsuario, !uid.isEmpty else { return }
        local.quitarDeContinuarViendo(idMedio: idMedio, para: uid)
        do {
            try await supabase.eliminarContinuarViendo(idMedio: idMedio)
        } catch {
            print("[RepositorioContinuarViendo] Error eliminando continuar viendo en Supabase: \(error.localizedDescription)")
        }
    }

    /**
     * Obtiene y sincroniza los registros de Continuar viendo de la cuenta activa usando Supabase como fuente de verdad
     * multi-dispositivo y SQLite como respaldo sin conexión.
     *
     * @return Arreglo sincronizado de EntidadMedia ordenado por última fecha de visualización descendente.
     */
    func obtenerContinuarViendoSincronizado() async -> [EntidadMedia] {
        guard let uid = supabase.idUsuario, !uid.isEmpty else {
            return []
        }

        do {
            let remotos = try await supabase.obtenerContinuarViendo()
            var mapaSincronizado: [String: EntidadMedia] = [:]

            for reg in remotos {
                let entidad = EntidadMedia(
                    idMedio: reg.idMedio,
                    tipo: ElementoMedia.normalizarTipoMedio(reg.tipoMedio),
                    titulo: reg.titulo,
                    urlPoster: ElementoMedia.normalizarUrlPoster(reg.urlPoster),
                    urlVideo: reg.urlVideo,
                    posicionActualMs: reg.posicionActualMs,
                    duracionMs: reg.duracionMs,
                    minutoActual: reg.minutoActual,
                    temporada: reg.temporada,
                    episodio: reg.episodio,
                    estaVisto: false,
                    estaGuardado: false,
                    marcaTiempoUltimoVisto: reg.marcaTiempoUltimoVisto
                )
                mapaSincronizado[reg.idMedio] = entidad
            }

            local.guardarEntidadesMultimedia(mapaSincronizado, para: uid)

            let ordenados = mapaSincronizado.values
                .filter { $0.esElegibleContinuarViendo }
                .sorted { $0.marcaTiempoUltimoVisto > $1.marcaTiempoUltimoVisto }
            return await LocalizadorTitulosTmdb.compartido.localizarEntidades(ordenados)
        } catch {
            print("[RepositorioContinuarViendo] Error consultando continuar viendo remoto, usando SQLite: \(error.localizedDescription)")
            let locales = local.obtenerListaContinuarViendo(para: uid)
            return await LocalizadorTitulosTmdb.compartido.localizarEntidades(locales)
        }
    }

    /**
     * Recupera la posición guardada en milisegundos para una película o episodio concreto de la cuenta activa.
     *
     * @param idMedio Identificador TMDB o enlace del contenido multimedia.
     * @param temporada Número de temporada opcional (solo para series).
     * @param episodio Número de episodio opcional (solo para series).
     * @return Posición de reanudación en milisegundos (0 si no hay progreso previo o ya estaba al final).
     */
    func obtenerPosicionGuardadaMs(idMedio: String, temporada: Int? = nil, episodio: Int? = nil) async -> Int64 {
        guard let uid = supabase.idUsuario, !uid.isEmpty else { return 0 }
        let tmdbObjetivo = ElementoMedia.extraerIdTmdb(desde: idMedio)

        /**
         * Comprueba si una entidad local coincide con el identificador TMDB, idMedio y episodio buscados.
         *
         * @param entidad Entidad EntidadMedia almacenada para la cuenta actual.
         * @return true si corresponde al mismo título y episodio; false en caso contrario.
         */
        func coincideEntidad(_ entidad: EntidadMedia) -> Bool {
            let coincideId: Bool
            if entidad.idMedio == idMedio {
                coincideId = true
            } else if let tmdbObjetivo, let tmdbEntidad = ElementoMedia.extraerIdTmdb(desde: entidad.idMedio) {
                coincideId = (tmdbObjetivo == tmdbEntidad)
            } else {
                coincideId = false
            }
            guard coincideId else { return false }

            if let temporada, let episodio {
                if let tempEntidad = entidad.temporada, let epEntidad = entidad.episodio {
                    return tempEntidad == temporada && epEntidad == episodio
                }
                return true
            }
            return true
        }

        /**
         * Extrae la posición reanudable en milisegundos descartando valores menores de 4 segundos o ya al final del vídeo.
         *
         * @param entidad Entidad EntidadMedia cuyo progreso se evalúa.
         * @return Posición en milisegundos válida para reanudar, o 0 si debe empezar desde el principio.
         */
        func posicionUtilizable(desde entidad: EntidadMedia) -> Int64 {
            let msCrudos = entidad.posicionActualMs > 0 ? entidad.posicionActualMs : Int64(entidad.minutoActual) * 60_000
            guard msCrudos > 4_000 else { return 0 }
            if entidad.duracionMs > 20_000 && msCrudos >= entidad.duracionMs - 10_000 {
                return 0
            }
            return msCrudos
        }

        if let desdeInicio = EstadoInicio.compartido.continuarViendo.first(where: coincideEntidad) {
            let pos = posicionUtilizable(desde: desdeInicio)
            if pos > 0 { return pos }
        }
        if let desdeLocal = local.cargarEntidadesMultimedia(para: uid).values.first(where: coincideEntidad) {
            let pos = posicionUtilizable(desde: desdeLocal)
            if pos > 0 { return pos }
        }

        if let remotos = try? await supabase.obtenerContinuarViendo() {
            for reg in remotos {
                let entidad = EntidadMedia(
                    idMedio: reg.idMedio,
                    tipo: ElementoMedia.normalizarTipoMedio(reg.tipoMedio),
                    titulo: reg.titulo,
                    urlPoster: ElementoMedia.normalizarUrlPoster(reg.urlPoster),
                    urlVideo: reg.urlVideo,
                    posicionActualMs: reg.posicionActualMs,
                    duracionMs: reg.duracionMs,
                    minutoActual: reg.minutoActual,
                    temporada: reg.temporada,
                    episodio: reg.episodio,
                    estaVisto: false,
                    estaGuardado: false,
                    marcaTiempoUltimoVisto: reg.marcaTiempoUltimoVisto
                )
                if coincideEntidad(entidad) {
                    local.guardarMedio(entidad, para: uid)
                    let pos = posicionUtilizable(desde: entidad)
                    if pos > 0 { return pos }
                }
            }
        }

        return 0
    }

    /**
     * Marca un título como visto en la cuenta activa (SQLite y Supabase), retirándolo de Continuar viendo.
     *
     * @param elemento Elemento ElementoMedia completado por el usuario.
     * @throws Error si falla el guardado en la tabla watched de Supabase.
     */
    func marcarComoVisto(elemento: ElementoMedia) async throws {
        try await RepositorioVistos.compartido.marcarComoVisto(elemento: elemento)
    }

    /**
     * Unifica la lógica al completar un episodio de una serie (desde el reproductor o manualmente):
     * lo marca visto en local y Supabase, comprueba en TMDB si es el final de la última temporada y,
     * si lo es, marca la serie como vista y la retira de Continuar viendo; en caso contrario, encola
     * el siguiente episodio con posición 0 y sin URL caducable.
     */
    func procesarEpisodioCompletado(
        idTmdbSerie: Int,
        tituloSerie: String,
        urlPoster: String?,
        temporada: Int,
        episodio: Int,
        idMedioOriginal: String? = nil
    ) async {
        AlmacenLocal.compartido.establecerEpisodioVisto(
            idEpisodio: "\(idTmdbSerie)_s\(temporada)_e\(episodio)",
            visto: true
        )
        await supabase.fuenteVistos.marcarEpisodioVisto(
            idTmdbSerie: String(idTmdbSerie),
            temporada: temporada,
            episodio: episodio,
            visto: true
        )
        guard let estado = await ClienteTmdb.compartido.obtenerEstadoTemporadasSerie(idTmdb: idTmdbSerie),
              let ultima = estado.temporadas.last else {
            return
        }
        let idSerieTexto = String(idTmdbSerie)
        if temporada >= ultima.numero && episodio >= ultima.totalEpisodios {
            try? await marcarComoVisto(
                elemento: ElementoMultimedia(
                    id: idSerieTexto,
                    titulo: tituloSerie,
                    tipo: "serie",
                    urlPoster: urlPoster,
                    valoracion: estado.valoracion,
                    enlace: "tmdb://tv/\(idTmdbSerie)"
                )
            )
            await quitarDeContinuarViendo(idMedio: idSerieTexto)
            if let idMedioOriginal, idMedioOriginal != idSerieTexto {
                await quitarDeContinuarViendo(idMedio: idMedioOriginal)
            }
        } else if let siguiente = FuenteDatosDetallesTmdb.calcularSiguienteEpisodio(
            temporadas: estado.temporadas,
            temporadaActual: temporada,
            episodioActual: episodio
        ) {
            await guardarProgresoDetallado(
                idMedio: idSerieTexto,
                titulo: tituloSerie,
                urlPoster: urlPoster ?? "",
                urlVideo: "",
                tipoMedio: "serie",
                posicionMs: 0,
                duracionMs: 0,
                temporada: siguiente.temporada,
                episodio: siguiente.episodio
            )
        }
    }
}
