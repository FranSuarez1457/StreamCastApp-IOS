import Foundation

/// Representa una fila dinámica de recomendaciones personalizadas en la pantalla Inicio.
struct FilaRecomendacionInicio: Identifiable, Hashable {
    let id: String
    let titulo: String
    let elementos: [ElementoMultimedia]
}

/// Motor puro de personalización que calcula banner destacado, "Recomendados para ti", dos filas "Porque viste..." y filas por listas.
enum MotorRecomendacionesInicio {
    /**
     * Construye el banner principal mezclando recomendaciones personalizadas del usuario con las tendencias de TMDB.
     *
     * @param tendencias Lista de tendencias semanales de TMDB.
     * @param recomendados Lista de títulos recomendados según la actividad del usuario.
     * @return Tupla con hasta 8 títulos deduplicados y la etiqueta de insignia del banner.
     */
    static func construirBannerPersonalizado(
        tendencias: [ElementoMultimedia],
        recomendados: [ElementoMultimedia]
    ) -> (elementos: [ElementoMultimedia], etiqueta: String) {
        let destacadosPersonales = recomendados.filter { ($0.urlFondo ?? $0.urlPoster)?.isEmpty == false }
        guard !destacadosPersonales.isEmpty else {
            return (Array(tendencias.prefix(8)), "TENDENCIAS HOY")
        }

        var combinados: [ElementoMultimedia] = []
        var claves = Set<String>()

        for elemento in destacadosPersonales.prefix(4) {
            if claves.insert(elemento.claveIdentidadUnica).inserted {
                combinados.append(elemento)
            }
        }
        for elemento in tendencias {
            guard combinados.count < 8 else { break }
            if claves.insert(elemento.claveIdentidadUnica).inserted {
                combinados.append(elemento)
            }
        }
        return (combinados, "SELECCIÓN PARA TI")
    }

    /**
     * Genera las secciones personalizadas de Inicio: "Recomendados para ti", hasta 2 filas "Porque viste..." y filas por listas personalizadas.
     *
     * @param vistos Historial de títulos vistos del usuario.
     * @param favoritos Títulos guardados en "Mi Lista".
     * @param listas Listas personalizadas del usuario en Supabase.
     * @return Tupla con recomendadosParaTi, filasPorqueViste y recomendacionesListas.
     */
    static func generarPersonalizacion(
        vistos: [ElementoMultimedia],
        favoritos: [ElementoMultimedia],
        listas: [RegistroListaUsuario]
    ) async -> (
        recomendadosParaTi: [ElementoMultimedia],
        filasPorqueViste: [FilaRecomendacionInicio],
        recomendacionesListas: [FilaRecomendacionInicio]
    ) {
        let excluidos = Set((vistos + favoritos).map(\.claveIdentidadUnica))

        // 1. Hasta 2 filas "Porque viste..."
        var filasPorqueViste: [FilaRecomendacionInicio] = []
        var semillasVistas: [ElementoMultimedia] = []
        var clavesSemillas = Set<String>()
        for elemento in vistos where elemento.idTmdb != nil {
            if clavesSemillas.insert(elemento.claveIdentidadUnica).inserted {
                semillasVistas.append(elemento)
                if semillasVistas.count == 2 { break }
            }
        }

        for (indice, semilla) in semillasVistas.enumerated() {
            guard let idTmdb = semilla.idTmdb else { continue }
            let recs = (try? await ClienteTmdb.compartido.obtenerRecomendaciones(idTmdb: idTmdb, esSerie: semilla.esSerie)) ?? []
            if !recs.isEmpty {
                filasPorqueViste.append(
                    FilaRecomendacionInicio(
                        id: "porque_viste_\(indice + 1)_\(semilla.claveIdentidadUnica)",
                        titulo: GestorIdioma.textoSincrono("porque_viste_formato", semilla.titulo),
                        elementos: recs
                    )
                )
            }
        }

        // 2. Fila "Recomendados para ti" (combinando favoritos y vistos)
        var recomendadosAcumulados: [ElementoMultimedia] = []
        var clavesRecomendados = Set<String>()
        let semillasParaTi = Array((favoritos.prefix(2) + semillasVistas.prefix(2)))
        for semilla in semillasParaTi {
            guard let idTmdb = semilla.idTmdb else { continue }
            let recs = (try? await ClienteTmdb.compartido.obtenerRecomendaciones(idTmdb: idTmdb, esSerie: semilla.esSerie)) ?? []
            for rec in recs where !excluidos.contains(rec.claveIdentidadUnica) {
                if clavesRecomendados.insert(rec.claveIdentidadUnica).inserted {
                    recomendadosAcumulados.append(rec)
                }
            }
        }

        // 3. Recomendaciones basadas en hasta 2 listas personalizadas del usuario
        var filasListas: [FilaRecomendacionInicio] = []
        for lista in listas.prefix(2) {
            guard let elementosLista = try? await ClienteSupabase.compartido.obtenerElementosLista(idLista: lista.id),
                  let representativo = elementosLista.first(where: { $0.idTmdb != nil }),
                  let idTmdb = representativo.idTmdb else {
                continue
            }
            let recs = (try? await ClienteTmdb.compartido.obtenerRecomendaciones(idTmdb: idTmdb, esSerie: representativo.esSerie)) ?? []
            let clavesLista = Set(elementosLista.map(\.claveIdentidadUnica))
            let filtrados = recs.filter { !clavesLista.contains($0.claveIdentidadUnica) }
            if !filtrados.isEmpty {
                filasListas.append(
                    FilaRecomendacionInicio(
                        id: "lista_\(lista.id)",
                        titulo: GestorIdioma.textoSincrono("basado_en_lista_formato", lista.nombre),
                        elementos: filtrados
                    )
                )
            }
        }

        return (Array(recomendadosAcumulados.prefix(18)), filasPorqueViste, filasListas)
    }
}
