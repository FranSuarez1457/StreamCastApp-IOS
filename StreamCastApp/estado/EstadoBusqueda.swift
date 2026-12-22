import Foundation

/// Estado compartido para la pantalla Buscar / Explorar respaldado por ReglasBusquedaCatalogo y casos de uso de catálogo.
@MainActor
final class EstadoBusqueda: ObservableObject {
    static let compartido = EstadoBusqueda()

    @Published var consulta: String = ""
    @Published var coleccionActiva: ColeccionExplorar? = nil
    @Published var categoriaSeleccionada: String = "Todos"
    @Published var tipoFiltroSeleccionado: String = "Todo"
    @Published var resultados: [ElementoMedia] = []
    @Published var paginaActual: Int = 1
    @Published var estaCargando: Bool = false
    @Published var esUltimaPagina: Bool = false

    let categorias = ReglasBusquedaCatalogo.categoriasExplorar
    let colecciones = ColeccionExplorar.todasLasColecciones

    /**
     * Inicializador privado para garantizar el patrón singleton en EstadoBusqueda.
     */
    private init() {}

    /**
     * Filtra los resultados de búsqueda actuales aplicando ReglasBusquedaCatalogo según el chip de tipo activo.
     *
     * @return Arreglo de ElementoMedia que cumplen el filtro seleccionado.
     */
    var resultadosFiltrados: [ElementoMedia] {
        ReglasBusquedaCatalogo.filtrarPorTipo(resultados, tipoFiltro: tipoFiltroSeleccionado)
    }

    /**
     * Ejecuta una búsqueda paginada mediante BuscarContenido o ObtenerColeccionExplorar del contenedor de dependencias.
     *
     * @param reiniciar Si es true reinicia la paginación a la página 1 y limpia resultados previos.
     */
    func ejecutarBusqueda(reiniciar: Bool = true) async {
        let consultaLimpia = consulta.trimmingCharacters(in: .whitespacesAndNewlines)
        if consultaLimpia.isEmpty && coleccionActiva == nil {
            resultados = []
            return
        }
        if reiniciar {
            paginaActual = 1
            esUltimaPagina = false
            resultados = []
        }
        guard !estaCargando && !esUltimaPagina else { return }
        estaCargando = true
        let deps = ContenedorDependencias.compartido
        do {
            let obtenidos: [ElementoMedia]
            if let coleccion = coleccionActiva {
                obtenidos = try await deps.obtenerColeccionExplorar.ejecutar(coleccion: coleccion, pagina: paginaActual)
            } else {
                obtenidos = try await deps.buscarContenido.ejecutar(consulta: consultaLimpia, pagina: paginaActual)
            }
            if obtenidos.isEmpty {
                esUltimaPagina = true
            } else {
                let clavesExistentes = Set(resultados.map(\.claveIdentidadUnica))
                resultados.append(contentsOf: obtenidos.filter { !clavesExistentes.contains($0.claveIdentidadUnica) })
                paginaActual += 1
            }
        } catch {
            // Ignoramos silenciosamente si falla una página
        }
        estaCargando = false
    }
}
