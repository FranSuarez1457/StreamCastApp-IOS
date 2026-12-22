import SwiftUI
import UIKit

/// Pantalla principal del reproductor a pantalla completa (horizontal bloqueado, PiP 16:9, siguiente episodio automático, reproductor externo y Cast).
struct PantallaReproductor: View {
    let datos: DatosReproduccion

    @Environment(\.dismiss) private var cerrar
    @Environment(\.scenePhase) private var faseEscena
    @EnvironmentObject var enrutador: EnrutadorApp
    @StateObject private var controlador = VistaModeloReproductorVLC()
    @StateObject private var controladorPiP = ControladorPiPReproductor()
    @StateObject private var controladorSiguiente = ControladorSiguienteEpisodio()
    @ObservedObject private var gestorCast = GestorCast.compartido

    @State private var datosActuales: DatosReproduccion
    @State private var mostrarHojaPistas = false
    @State private var mostrarHojaCast = false
    @State private var mostrarControles = true
    @State private var estaArrastrandoBarra = false
    @State private var posicionBarra: Double = 0
    @State private var tareaOcultadoAutomatico: Task<Void, Never>? = nil
    @State private var direccionSaltoVisual: DireccionSalto? = nil
    @State private var tareaSaltoVisual: Task<Void, Never>? = nil

    private enum DireccionSalto {
        case atras
        case adelante
    }

    /**
     * Inicializa la pantalla del reproductor almacenando el paquete inicial de reproducción para soportar saltos al siguiente episodio.
     *
     * @param datos Paquete DatosReproduccion inicial del vídeo a reproducir.
     */
    init(datos: DatosReproduccion) {
        self.datos = datos
        _datosActuales = State(initialValue: datos)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            SuperficieVideoVLC(
                reproductor: controlador.reproductor,
                enModoPiP: controladorPiP.estaEnModoPiP,
                alCrearSuperficie: { vistaSuperficie in
                    controladorPiP.configurar(vistaOrigen: vistaSuperficie, reproductor: controlador.reproductor)
                }
            )
            .ignoresSafeArea()

            if !controladorPiP.estaEnModoPiP {
                if let dispositivoCast = gestorCast.dispositivoCastActivo {
                    VStack(spacing: 14) {
                        Image(systemName: "tv.badge.wifi.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(Color.naranjaCast)
                        Text(GestorIdioma.compartido.texto("enviando_a_formato", dispositivoCast.nombre))
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                        Text(datosActuales.titulo)
                            .font(.subheadline)
                            .foregroundStyle(Color.textoSecundario)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                    .allowsHitTesting(false)
                }

                // Capa de gestos: toque simple (mostrar/ocultar) y doble toque izq/der (±10 s)
                HStack(spacing: 0) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { activarSaltoDobleToque(.atras) }
                        .onTapGesture(count: 1) { alternarVisibilidadControles() }

                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { activarSaltoDobleToque(.adelante) }
                        .onTapGesture(count: 1) { alternarVisibilidadControles() }
                }
                .ignoresSafeArea()

                if let direccion = direccionSaltoVisual {
                    HStack {
                        if direccion == .atras {
                            pildoraFeedbackSalto(icono: "backward.fill", texto: "-10 s").padding(.leading, 48)
                            Spacer()
                        } else {
                            Spacer()
                            pildoraFeedbackSalto(icono: "forward.fill", texto: "+10 s").padding(.trailing, 48)
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    .allowsHitTesting(false)
                }

                // Avisos superiores (reanudación y cambio automático de servidor)
                VStack(spacing: 8) {
                    if let textoReanudacion = controlador.textoAvisoReanudacion {
                        pildoraAvisoSuperior(icono: "clock.arrow.circlepath", texto: textoReanudacion, colorBorde: .acentoPrincipalBrillante)
                    }
                    if let avisoServidor = controlador.avisoCambioServidor {
                        pildoraAvisoSuperior(icono: "arrow.triangle.2.circlepath", texto: avisoServidor, colorBorde: .amarilloOro)
                    }
                    Spacer()
                }
                .padding(.top, 64)
                .allowsHitTesting(false)

                if controlador.estaCargandoBuffer && controlador.mensajeError == nil {
                    ProgressView()
                        .scaleEffect(1.4)
                        .tint(.acentoPrincipalBrillante)
                        .allowsHitTesting(false)
                }

                if let mensajeError = controlador.mensajeError {
                    VStack(spacing: 14) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(Color.acentoSecundario)
                        Text(mensajeError)
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        HStack(spacing: 10) {
                            if !datosActuales.idMedio.isEmpty {
                                Button("Elegir otra fuente") { abrirDetalleParaOtraFuente() }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(Color.acentoPrincipalBrillante)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                            Button("Reproductor externo") {
                                LanzadorReproductorExterno.abrir(urlVideo: controlador.urlActivaActual, titulo: datosActuales.titulo)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Color.acentoPrincipal)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())

                            Button("Cerrar") { cerrar() }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Color.tarjetaOscuraElevada)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                    }
                    .padding()
                    .background(Color.black.opacity(0.85))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                if mostrarControles && controlador.mensajeError == nil {
                    ControlesReproductor(
                        titulo: datosActuales.titulo,
                        nombreCastActivo: gestorCast.nombreVisibleActivo,
                        hayCastActivo: gestorCast.hayCastActivo,
                        pipDisponible: controladorPiP.pipDisponible,
                        estaReproduciendo: controlador.estaReproduciendo,
                        segundosActuales: controlador.segundosActuales,
                        segundosTotales: controlador.segundosTotales,
                        estaArrastrandoBarra: $estaArrastrandoBarra,
                        posicionBarra: $posicionBarra,
                        alVolver: {
                            Task {
                                await controlador.guardarProgreso(datos: datosActuales)
                                cerrar()
                            }
                        },
                        alAlternarPiP: {
                            controladorPiP.alternarPiP()
                        },
                        alAbrirExterno: {
                            cancelarOcultadoAutomatico()
                            LanzadorReproductorExterno.abrir(urlVideo: controlador.urlActivaActual, titulo: datosActuales.titulo)
                        },
                        alAbrirPistas: {
                            cancelarOcultadoAutomatico()
                            controlador.cargarOpcionesPistas()
                            mostrarHojaPistas = true
                        },
                        alAbrirCast: {
                            cancelarOcultadoAutomatico()
                            mostrarHojaCast = true
                        },
                        alAlternarReproduccion: {
                            controlador.alternarReproduccion()
                            if controlador.estaReproduciendo { programarOcultadoAutomatico() } else { cancelarOcultadoAutomatico() }
                        },
                        alCambiarEdicionBarra: { editando in
                            estaArrastrandoBarra = editando
                            if editando {
                                cancelarOcultadoAutomatico()
                            } else {
                                controlador.saltarA(segundos: posicionBarra)
                                programarOcultadoAutomatico()
                            }
                        }
                    )
                    .transition(.opacity)
                }

                // Tarjeta flotante "SIGUIENTE EPISODIO" con cuenta atrás de 12 s
                if controladorSiguiente.mostrarTarjeta, let datosSig = controladorSiguiente.datosSiguiente {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            tarjetaSiguienteEpisodio(datosSiguiente: datosSig)
                        }
                    }
                    .padding(.trailing, 24)
                    .padding(.bottom, mostrarControles ? 92 : 24)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
        }
        .statusBarHidden(!mostrarControles || controladorPiP.estaEnModoPiP)
        .persistentSystemOverlays(.hidden)
        .sheet(isPresented: $mostrarHojaPistas, onDismiss: { programarOcultadoAutomatico() }) {
            HojaAudioSubtitulos(
                pistasAudio: controlador.pistasAudio,
                pistasSubtitulos: controlador.pistasSubtitulos,
                alSeleccionarAudio: { controlador.seleccionarAudio($0) },
                alSeleccionarSubtitulo: { controlador.seleccionarSubtitulo($0) }
            )
        }
        .sheet(isPresented: $mostrarHojaCast, onDismiss: { programarOcultadoAutomatico() }) {
            HojaDispositivosCast()
        }
        .onChange(of: controlador.estaReproduciendo) { reproduciendo in
            if reproduciendo {
                programarOcultadoAutomatico()
            } else {
                cancelarOcultadoAutomatico()
                withAnimation(.easeInOut(duration: 0.2)) { mostrarControles = true }
            }
        }
        .onChange(of: controlador.segundosActuales) { _ in
            controladorSiguiente.evaluarProgreso(
                segundosActuales: controlador.segundosActuales,
                segundosTotales: controlador.segundosTotales,
                finalizado: controlador.reproduccionFinalizada,
                alReproducirSiguiente: { siguiente in
                    reproducirSiguienteEpisodio(siguiente)
                }
            )
        }
        .onChange(of: controlador.reproduccionFinalizada) { finalizado in
            if finalizado {
                Task {
                    await controlador.guardarProgreso(datos: datosActuales)
                    if let siguiente = controladorSiguiente.datosSiguiente {
                        reproducirSiguienteEpisodio(siguiente)
                    } else {
                        cerrar()
                    }
                }
            }
        }
        .onChange(of: gestorCast.dispositivoCastActivo) { nuevoDispositivo in
            controlador.cambiarRenderizador(a: nuevoDispositivo?.elementoRenderizador)
        }
        .onChange(of: faseEscena) { fase in
            if fase == .background || fase == .inactive {
                Task { await controlador.guardarProgreso(datos: datosActuales) }
            }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            GestorOrientacion.compartido.bloquearHorizontal()
            if GestorPermisoRedLocal.compartido.estaConcedido {
                gestorCast.iniciarBusqueda()
            }
            controlador.iniciar(datos: datosActuales, renderizador: gestorCast.dispositivoCastActivo?.elementoRenderizador)
            controladorSiguiente.prepararSiAplica(desde: datosActuales)
            programarOcultadoAutomatico()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            GestorOrientacion.compartido.restaurarOrientacion()
            cancelarOcultadoAutomatico()
            tareaSaltoVisual?.cancel()
            controladorSiguiente.reiniciar()
            controladorPiP.limpiar()
            Task { await controlador.guardarProgreso(datos: datosActuales) }
            controlador.liberarRecursos()
        }
    }

    /**
     * Construye una píldora informativa superior para avisos de reanudación o cambio automático de servidor.
     *
     * @param icono Nombre del símbolo SF Symbol a mostrar a la izquierda.
     * @param texto Mensaje breve a mostrar.
     * @param colorBorde Color del icono y borde translúcido.
     * @return Vista cápsula estilizada.
     */
    private func pildoraAvisoSuperior(icono: String, texto: String, colorBorde: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icono)
                .foregroundStyle(colorBorde)
            Text(texto)
                .font(.subheadline.bold())
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(Color.black.opacity(0.8))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(colorBorde.opacity(0.6), lineWidth: 1))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    /**
     * Construye la tarjeta flotante "SIGUIENTE EPISODIO" con cuenta atrás de 12 segundos y botones de acción inmediata.
     *
     * @param datosSiguiente Paquete DatosReproduccion preparado para el siguiente capítulo.
     * @return Tarjeta estilizada lista para superponerse en la esquina inferior derecha.
     */
    private func tarjetaSiguienteEpisodio(datosSiguiente: DatosReproduccion) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(GestorIdioma.compartido.texto("siguiente_episodio_cuenta_formato", Int64(controladorSiguiente.segundosCuentaAtras)))
                .font(.caption2.bold())
                .foregroundStyle(Color.acentoPrincipalResplandor)

            Text(controladorSiguiente.tituloTarjeta)
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .lineLimit(2)

            HStack(spacing: 10) {
                Button {
                    reproducirSiguienteEpisodio(datosSiguiente)
                } label: {
                    Label("Reproducir ahora", systemImage: "play.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.acentoPrincipalBrillante)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button("Cancelar") {
                    controladorSiguiente.cancelarCuentaAtras()
                }
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.16))
                .foregroundStyle(.white)
                .clipShape(Capsule())
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(maxWidth: 310, alignment: .leading)
        .background(Color.black.opacity(0.86))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.acentoPrincipalBrillante.opacity(0.55), lineWidth: 1)
        )
    }

    /**
     * Guarda el progreso del episodio finalizado y arranca sin cerrar el reproductor el siguiente episodio de la serie.
     *
     * @param siguiente Paquete DatosReproduccion del siguiente capítulo.
     */
    private func reproducirSiguienteEpisodio(_ siguiente: DatosReproduccion) {
        let anterior = datosActuales
        datosActuales = siguiente
        controladorSiguiente.reiniciar()
        Task {
            await controlador.guardarProgreso(datos: anterior)
        }
        controlador.iniciar(datos: siguiente, renderizador: gestorCast.dispositivoCastActivo?.elementoRenderizador)
        controladorSiguiente.prepararSiAplica(desde: siguiente)
        programarOcultadoAutomatico()
    }

    /**
     * Construye la cápsula visual temporal que confirma el salto de ±10 s al hacer doble toque.
     *
     * @param icono Nombre del símbolo SF Symbol ("backward.fill" o "forward.fill").
     * @param texto Texto descriptivo del salto ("-10 s" o "+10 s").
     * @return Vista estilizada en formato cápsula translúcida.
     */
    private func pildoraFeedbackSalto(icono: String, texto: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icono)
            Text(texto)
        }
        .font(.headline.bold())
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.72))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.acentoPrincipalBrillante.opacity(0.6), lineWidth: 1))
    }

    /**
     * Alterna la visibilidad de la superposición de controles y reprograma el auto-ocultado si está reproduciendo.
     */
    private func alternarVisibilidadControles() {
        withAnimation(.easeInOut(duration: 0.25)) { mostrarControles.toggle() }
        if mostrarControles && controlador.estaReproduciendo { programarOcultadoAutomatico() } else { cancelarOcultadoAutomatico() }
    }

    /**
     * Ejecuta un salto de 10 segundos hacia atrás o hacia delante tras un doble toque y muestra feedback visual breve.
     *
     * @param direccion Dirección del salto (.atras o .adelante).
     */
    private func activarSaltoDobleToque(_ direccion: DireccionSalto) {
        controlador.saltarRelativo(segundos: direccion == .adelante ? 10 : -10)
        withAnimation(.easeOut(duration: 0.15)) { direccionSaltoVisual = direccion }
        tareaSaltoVisual?.cancel()
        tareaSaltoVisual = Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { direccionSaltoVisual = nil }
        }
        if mostrarControles && controlador.estaReproduciendo { programarOcultadoAutomatico() }
    }

    /**
     * Programa una tarea asíncrona que oculta automáticamente los controles tras 3,5 segundos durante la reproducción.
     */
    private func programarOcultadoAutomatico() {
        cancelarOcultadoAutomatico()
        guard controlador.estaReproduciendo, !estaArrastrandoBarra, !mostrarHojaPistas, !mostrarHojaCast else { return }
        tareaOcultadoAutomatico = Task {
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            if controlador.estaReproduciendo && !estaArrastrandoBarra && !mostrarHojaPistas && !mostrarHojaCast {
                withAnimation(.easeInOut(duration: 0.28)) { mostrarControles = false }
            }
        }
    }

    /**
     * Cancela cualquier temporizador pendiente de auto-ocultado de la interfaz del reproductor.
     */
    private func cancelarOcultadoAutomatico() {
        tareaOcultadoAutomatico?.cancel()
        tareaOcultadoAutomatico = nil
    }

    /**
     * Cierra el reproductor ante un enlace caducado o fallido y navega a la ficha del título para elegir otra fuente.
     */
    private func abrirDetalleParaOtraFuente() {
        let elementoRespaldo = ElementoMultimedia(
            id: datosActuales.idTmdbSerie.map(String.init) ?? datosActuales.idMedio,
            titulo: datosActuales.tituloSerie ?? datosActuales.titulo,
            tipo: datosActuales.tipoMedio,
            urlPoster: datosActuales.urlPoster,
            enlace: datosActuales.idMedio
        )
        cerrar()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            enrutador.navegar(a: .detalleMultimedia(elementoRespaldo))
        }
    }
}
