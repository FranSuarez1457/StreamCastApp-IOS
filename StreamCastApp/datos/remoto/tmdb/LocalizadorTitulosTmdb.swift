import Foundation

/// Metadatos localizados de un título obtenidos desde TMDB en el idioma seleccionado por el usuario.
struct MetadatosLocalizadosTmdb {
    let titulo: String
    let urlPoster: String?
    let urlFondo: String?
    let sinopsis: String?
}

/// Servicio con caché en memoria por idioma que traduce títulos de Continuar viendo, Vistos, Mi Lista y listas según GestorIdioma.
actor LocalizadorTitulosTmdb {
    static let compartido = LocalizadorTitulosTmdb()

    private let http = EjecutorHttpTmdb()
    private var cache: [String: MetadatosLocalizadosTmdb] = [:]

    /**
     * Inicializador privado para garantizar el patrón singleton en LocalizadorTitulosTmdb.
     */
    private init() {}

    /**
     * Consulta (o recupera de caché) el título y metadatos localizados en TMDB para un identificador y tipo de medio.
     *
     * @param idTmdb Identificador numérico TMDB de la película o serie.
     * @param esSerie true si es serie (/tv); false si es película (/movie).
     * @param codigoIdioma Código BCP-47 de idioma para TMDB (por ejemplo, "es-ES" o "en-US").
     * @return Instancia MetadatosLocalizadosTmdb o nil si la petición falla o está sin conexión.
     */
    func obtenerMetadatos(idTmdb: Int, esSerie: Bool, codigoIdioma: String = GestorIdioma.codigoTmdbActual()) async -> MetadatosLocalizadosTmdb? {
        let tipoRuta = esSerie ? "tv" : "movie"
        let claveCache = "\(codigoIdioma)|\(tipoRuta)|\(idTmdb)"
        if let guardado = cache[claveCache] {
            return guardado
        }

        do {
            let json = try await http.obtenerJSON(
                ruta: "/\(tipoRuta)/\(idTmdb)",
                parametros: [URLQueryItem(name: "language", value: codigoIdioma)]
            )
            let tituloCrudo = (esSerie ? json["name"] as? String : json["title"] as? String)
                ?? (json["title"] as? String)
                ?? (json["name"] as? String)
                ?? ""
            let tituloLimpio = tituloCrudo.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tituloLimpio.isEmpty else { return nil }

            let rutaPoster = (json["poster_path"] as? String).flatMap { $0.isEmpty ? nil : "\(Constantes.urlBaseImagenTmdb)\($0)" }
            let rutaFondo = (json["backdrop_path"] as? String).flatMap { $0.isEmpty ? nil : "\(Constantes.urlBaseFondoTmdb)\($0)" }
            let sinopsis = (json["overview"] as? String).flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }

            let resultado = MetadatosLocalizadosTmdb(
                titulo: tituloLimpio,
                urlPoster: rutaPoster,
                urlFondo: rutaFondo,
                sinopsis: sinopsis
            )
            cache[claveCache] = resultado
            return resultado
        } catch {
            return nil
        }
    }

    /**
     * Localiza un ElementoMedia de Supabase/caché al idioma activo conservando intactos sus identificadores y enlaces.
     *
     * @param elemento ElementoMedia original recuperado de Supabase o caché local.
     * @param codigoIdioma Código BCP-47 del idioma activo.
     * @return Copia de ElementoMedia con título, póster y sinopsis en el idioma actual (o el original si no hay red).
     */
    func localizarElemento(_ elemento: ElementoMedia, codigoIdioma: String = GestorIdioma.codigoTmdbActual()) async -> ElementoMedia {
        var idTmdb = elemento.idTmdb
        if idTmdb == nil && !elemento.titulo.isEmpty {
            idTmdb = (await RepositorioCatalogo.compartido.resolverElementoPorTitulo(
                titulo: elemento.titulo,
                esSerie: elemento.esSerie
            ))?.idTmdb
        }
        guard let idResuelto = idTmdb,
              let meta = await obtenerMetadatos(idTmdb: idResuelto, esSerie: elemento.esSerie, codigoIdioma: codigoIdioma) else {
            return elemento
        }

        return ElementoMedia(
            id: elemento.id,
            titulo: meta.titulo,
            tipo: elemento.tipo,
            urlPoster: meta.urlPoster ?? elemento.urlPoster,
            urlFondo: meta.urlFondo ?? elemento.urlFondo,
            anio: elemento.anio,
            valoracion: elemento.valoracion,
            informacion: elemento.informacion,
            sinopsis: meta.sinopsis ?? elemento.sinopsis,
            enlace: elemento.enlace,
            plataforma: elemento.plataforma
        )
    }

    /**
     * Localiza en paralelo una lista de ElementoMedia al idioma activo preservando su orden original.
     *
     * @param elementos Arreglo de ElementoMedia procedentes de Vistos, Mi Lista o listas personalizadas.
     * @return Arreglo de ElementoMedia con títulos actualizados al idioma seleccionado.
     */
    func localizarElementos(_ elementos: [ElementoMedia]) async -> [ElementoMedia] {
        guard !elementos.isEmpty else { return [] }
        let idioma = GestorIdioma.codigoTmdbActual()
        return await withTaskGroup(of: (Int, ElementoMedia).self) { grupo in
            for (indice, elemento) in elementos.enumerated() {
                grupo.addTask {
                    let localizado = await self.localizarElemento(elemento, codigoIdioma: idioma)
                    return (indice, localizado)
                }
            }
            var salida = elementos
            for await (indice, localizado) in grupo {
                salida[indice] = localizado
            }
            return salida
        }
    }

    /**
     * Localiza una EntidadMedia de Continuar viendo al idioma activo sin alterar progreso, episodio ni imagen de fondo.
     *
     * @param entidad EntidadMedia almacenada en Supabase/SQLite.
     * @param codigoIdioma Código BCP-47 del idioma activo.
     * @return Copia de EntidadMedia con el título en el idioma seleccionado.
     */
    func localizarEntidad(_ entidad: EntidadMedia, codigoIdioma: String = GestorIdioma.codigoTmdbActual()) async -> EntidadMedia {
        let tipoNormalizado = (entidad.tipo ?? "").lowercased()
        let esSerie = tipoNormalizado == "tv" || tipoNormalizado == "serie" || entidad.temporada != nil
        var idTmdb = ElementoMedia.extraerIdTmdb(desde: entidad.idMedio)
        if idTmdb == nil, let titulo = entidad.titulo, !titulo.isEmpty {
            idTmdb = (await RepositorioCatalogo.compartido.resolverElementoPorTitulo(
                titulo: titulo,
                esSerie: esSerie
            ))?.idTmdb
        }
        guard let idResuelto = idTmdb,
              let meta = await obtenerMetadatos(idTmdb: idResuelto, esSerie: esSerie, codigoIdioma: codigoIdioma) else {
            return entidad
        }

        var copia = entidad
        copia.titulo = meta.titulo
        if (copia.urlPoster ?? "").isEmpty {
            copia.urlPoster = meta.urlFondo ?? meta.urlPoster
        }
        return copia
    }

    /**
     * Localiza en paralelo la lista de EntidadMedia de Continuar viendo al idioma activo preservando su orden.
     *
     * @param entidades Arreglo de EntidadMedia de Continuar viendo.
     * @return Arreglo de EntidadMedia con los títulos en el idioma seleccionado.
     */
    func localizarEntidades(_ entidades: [EntidadMedia]) async -> [EntidadMedia] {
        guard !entidades.isEmpty else { return [] }
        let idioma = GestorIdioma.codigoTmdbActual()
        return await withTaskGroup(of: (Int, EntidadMedia).self) { grupo in
            for (indice, entidad) in entidades.enumerated() {
                grupo.addTask {
                    let localizada = await self.localizarEntidad(entidad, codigoIdioma: idioma)
                    return (indice, localizada)
                }
            }
            var salida = entidades
            for await (indice, localizada) in grupo {
                salida[indice] = localizada
            }
            return salida
        }
    }
}
