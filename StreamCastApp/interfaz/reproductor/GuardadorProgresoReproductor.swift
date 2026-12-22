import Foundation

/// Controlador especializado en guardar el progreso en local/Supabase, marcar vistos (>= 92%) y aplicar Descarga Inteligente.
@MainActor
final class GuardadorProgresoReproductor {
    private var fechaUltimoGuardadoAutomatico: Date = .distantPast
    private var claveEpisodioCompletado: String? = nil

    /**
     * Reinicia la marca temporal del último guardado automático al comenzar una nueva reproducción.
     */
    func reiniciarTemporizador() {
        fechaUltimoGuardadoAutomatico = Date()
        claveEpisodioCompletado = nil
    }

    /**
     * Comprueba si han transcurrido al menos 15 segundos desde el último guardado automático periódico.
     *
     * @return true si corresponde ejecutar un auto-guardado; false en caso contrario.
     */
    func debeGuardarAutomaticamente() -> Bool {
        if Date().timeIntervalSince(fechaUltimoGuardadoAutomatico) >= 15 {
            fechaUltimoGuardadoAutomatico = Date()
            return true
        }
        return false
    }

    /**
     * Persiste el progreso actual en la cuenta activa (SQLite + Supabase), marca título/episodio como visto al superar
     * el 92% y elimina automáticamente el archivo descargado si la Descarga Inteligente está habilitada.
     *
     * @param datos Metadatos del contenido reproducido.
     * @param segundosActuales Posición actual en segundos.
     * @param segundosTotales Duración total conocida en segundos.
     * @param controladorReanudacion Controlador de reanudación para verificar que es seguro sobrescribir.
     * @param actualizarInicio Si es true refresca la fila "Continuar viendo" de Inicio al completar.
     */
    func guardar(
        datos: DatosReproduccion,
        segundosActuales: Double,
        segundosTotales: Double,
        controladorReanudacion: ControladorReanudacionReproductor,
        actualizarInicio: Bool = true
    ) async {
        guard segundosTotales > 10, segundosActuales >= 5 else { return }
        let posMs = Int64(segundosActuales * 1000)
        if controladorReanudacion.debeBloquearSobrescritura(posicionActualMs: posMs) {
            return
        }
        let durMs = Int64(segundosTotales * 1000)
        let alcanzoFinal = segundosActuales / segundosTotales >= 0.92
        let esSerie = datos.tipoMedio == "serie" || datos.numeroTemporada != nil
        let idSerieEfectivo = datos.idTmdbSerie ?? ElementoMultimedia.extraerIdTmdb(desde: datos.idMedio)
        let idProgreso = (esSerie && idSerieEfectivo != nil) ? String(idSerieEfectivo!) : datos.idMedio
        let tituloProgreso = esSerie ? (datos.tituloSerie ?? datos.titulo) : datos.titulo

        if !alcanzoFinal {
            await RepositorioMultimedia.compartido.guardarProgresoDetallado(
                idMedio: idProgreso,
                titulo: tituloProgreso,
                urlPoster: datos.urlPoster ?? "",
                urlVideo: datos.urlVideo,
                tipoMedio: datos.tipoMedio,
                posicionMs: posMs,
                duracionMs: durMs,
                temporada: datos.numeroTemporada,
                episodio: datos.numeroEpisodio
            )
            if actualizarInicio {
                await EstadoInicio.compartido.actualizarContinuarViendo()
            }
            return
        }

        let claveActual = esSerie
            ? "\(idSerieEfectivo ?? 0)_\(datos.numeroTemporada ?? 0)_\(datos.numeroEpisodio ?? 0)"
            : datos.idMedio
        guard claveEpisodioCompletado != claveActual else {
            if actualizarInicio {
                await EstadoInicio.compartido.actualizarContinuarViendo()
            }
            return
        }
        claveEpisodioCompletado = claveActual

        if esSerie {
            if let idSerie = idSerieEfectivo,
               let temporada = datos.numeroTemporada,
               let episodio = datos.numeroEpisodio {
                await RepositorioMultimedia.compartido.procesarEpisodioCompletado(
                    idTmdbSerie: idSerie,
                    tituloSerie: datos.tituloSerie ?? datos.titulo,
                    urlPoster: datos.urlPoster,
                    temporada: temporada,
                    episodio: episodio,
                    idMedioOriginal: datos.idMedio
                )
            }
        } else {
            var notaReal = "0.0"
            let idNumerico = ElementoMultimedia.extraerIdTmdb(desde: datos.idMedio)
            if let idNumerico,
               let det = try? await ClienteTmdb.compartido.obtenerDetallesPelicula(idTmdb: idNumerico),
               !det.valoracion.isEmpty {
                notaReal = det.valoracion
            }
            try? await RepositorioMultimedia.compartido.marcarComoVisto(
                elemento: ElementoMultimedia(
                    id: datos.idMedio,
                    titulo: datos.titulo,
                    tipo: "movie",
                    urlPoster: datos.urlPoster,
                    valoracion: notaReal,
                    enlace: datos.idMedio
                )
            )
            await RepositorioMultimedia.compartido.quitarDeContinuarViendo(idMedio: datos.idMedio)
        }
        GestorDescargas.compartido.eliminarSiDescargaInteligente(idMedio: datos.idMedio)
        if actualizarInicio {
            await EstadoInicio.compartido.actualizarContinuarViendo()
        }
    }
}
