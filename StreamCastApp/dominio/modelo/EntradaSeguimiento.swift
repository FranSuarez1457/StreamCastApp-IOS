import Foundation

/// Estado de seguimiento de una película o serie en la lista de seguimiento.
enum EstadoSeguimiento: String, Codable, CaseIterable {
    case pendiente = "PENDING"
    case viendo = "WATCHING"
    case completado = "COMPLETED"
}

/// Representa una entrada en la lista de seguimiento con valoración y progreso de episodios.
struct EntradaSeguimiento: Identifiable, Codable, Hashable {
    var id: Int { idMedio }
    var idLocal: Int64 = 0
    var idMedio: Int = 0
    var titulo: String = ""
    var rutaPoster: String? = nil
    var tipoMedio: String = "movie"
    var estado: EstadoSeguimiento = .pendiente
    var valoracionUsuario: Float? = nil
    var fechaAgregado: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    var episodiosVistos: Int = 0
    var episodiosTotales: Int = 0

    /**
     * Calcula el porcentaje de episodios completados aplicando ReglasSeguimiento.
     *
     * @return Porcentaje completado entre 0.0 y 100.0.
     */
    var porcentajeProgreso: Double {
        ReglasSeguimiento.calcularProgresoEpisodios(episodiosVistos: episodiosVistos, episodiosTotales: episodiosTotales)
    }
}

/// Reglas puras de dominio para calcular progreso, normalizar, deduplicar y ordenar seguimientos.
enum ReglasSeguimiento {
    /**
     * Calcula el porcentaje de progreso de episodios vistos de una serie acotado entre 0 y 100.
     *
     * @param episodiosVistos Cantidad de episodios vistos por el usuario.
     * @param episodiosTotales Número total de episodios disponibles en la serie.
     * @return Porcentaje completado entre 0.0 y 100.0.
     */
    static func calcularProgresoEpisodios(episodiosVistos: Int, episodiosTotales: Int) -> Double {
        guard episodiosTotales > 0 else { return 0.0 }
        let proporcion = Double(episodiosVistos) / Double(episodiosTotales) * 100.0
        return min(100.0, max(0.0, proporcion))
    }

    /**
     * Normaliza una entrada de seguimiento recortando espacios, acotando contadores y saneando valoraciones.
     *
     * @param entrada Registro EntradaSeguimiento original sin normalizar.
     * @return Registro EntradaSeguimiento saneado y consistente.
     */
    static func normalizarEntrada(_ entrada: EntradaSeguimiento) -> EntradaSeguimiento {
        var copia = entrada
        copia.titulo = entrada.titulo.trimmingCharacters(in: .whitespacesAndNewlines)
        copia.episodiosVistos = max(0, entrada.episodiosVistos)
        copia.episodiosTotales = max(0, entrada.episodiosTotales)
        if copia.episodiosTotales > 0 && copia.episodiosVistos > copia.episodiosTotales {
            copia.episodiosVistos = copia.episodiosTotales
        }
        if let nota = entrada.valoracionUsuario {
            copia.valoracionUsuario = min(10.0, max(0.0, nota))
        }
        return copia
    }

    /**
     * Inserta o actualiza una entrada dentro de una lista existente evitando duplicados por idMedio.
     *
     * @param existentes Lista actual de entradas de seguimiento.
     * @param entrante Nueva entrada o actualización a fusionar.
     * @return Arreglo actualizado sin duplicados con la entrada más reciente al inicio.
     */
    static func fusionarSinDuplicados(existentes: [EntradaSeguimiento], entrante: EntradaSeguimiento) -> [EntradaSeguimiento] {
        let normalizada = normalizarEntrada(entrante)
        var mapa = Dictionary(uniqueKeysWithValues: existentes.map { ($0.idMedio, $0) })
        mapa[normalizada.idMedio] = normalizada
        return ordenarPorFechaAgregado(Array(mapa.values))
    }

    /**
     * Ordena un listado de entradas de seguimiento desde la más reciente hasta la más antigua.
     *
     * @param entradas Arreglo de EntradaSeguimiento a ordenar.
     * @return Arreglo ordenado por fechaAgregado descendente.
     */
    static func ordenarPorFechaAgregado(_ entradas: [EntradaSeguimiento]) -> [EntradaSeguimiento] {
        entradas.sorted { $0.fechaAgregado > $1.fechaAgregado }
    }
}
