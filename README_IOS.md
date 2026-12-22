# StreamCastApp (iOS / iPadOS — Swift & SwiftUI)

Aplicación nativa de streaming multimedia desarrollada en **Swift 5.9 / SwiftUI** (iOS 16.0+) con arquitectura limpia (**Clean Architecture + MVVM**) alineada 1:1 con la versión de Android, integración con **TMDB**, **Supabase**, **VLCKit**, **Google Cast / AirPlay**, almacenamiento local seguro en **Keychain + SQLite3**, descargas offline en segundo plano y soporte bilingüe **Español / Inglés**.

---

## 1. Arquitectura del proyecto

El código fuente de la aplicación (`StreamCastApp/`) sigue la misma separación por capas y responsabilidades que Android (157 archivos Swift en 25 carpetas) más el target de pruebas unitarias (`StreamCastAppTests/`, 4 archivos Swift):

- `StreamCastApp/` — Punto de entrada (`AplicacionStreamCast.swift`, `DelegadoAplicacion.swift`), `Info.plist`, catálogo de idiomas `Localizable.xcstrings`, `Assets.xcassets` y plantilla `Secretos.ejemplo.plist`.
- `datos/`
  - `local/` — Almacenamiento seguro en iOS Keychain (`AlmacenKeychain`), base de datos SQLite3 (`BaseDatosApp`, `DaoMedia`, `DaoDescargas`), entidades y fuentes de datos locales.
  - `remoto/tmdb/` — Cliente HTTP, mapeador JSON, localizador de títulos con caché por idioma (`LocalizadorTitulosTmdb`) y fuentes remotas de catálogo, búsqueda y detalles de TMDB.
  - `remoto/supabase/` — Autenticación JWT, almacén de sesión en Keychain y fuentes remotas de favoritos, vistos, continuar viendo, listas personalizadas, Real-Debrid y streams propios.
  - `remoto/streams/` — Consultas a complementos, analizador de metadatos, ordenador de fuentes y resolutor de Real-Debrid.
  - `repositorio/` — 9 repositorios de dominio (incluyendo el contrato sustituible `ProtocoloRepositorioCatalogo` para pruebas con mocks).
- `dominio/`
  - `modelo/` — Modelos de dominio (`ElementoMedia`, `Episodio`, `DetallesMultimedia`, `OpcionStream`, `EntradaSeguimiento`, `PerfilUsuario`, `Plataforma`).
  - `reglas/` — Reglas puras de filtrado y colecciones (`ReglasBusquedaCatalogo`).
  - `acciones/` — 50 casos de uso de una sola responsabilidad repartidos en 9 subcarpetas (`autenticacion`, `catalogo`, `descargas`, `favoritos`, `listas`, `progreso`, `realdebrid`, `streams`, `vistos`).
- `estado/` — ViewModels observables por pantalla (`EstadoInicio`, `EstadoCatalogo`, `EstadoBusqueda`, `EstadoPerfil`, `EstadosNavegacionApp`) y motor de recomendaciones (`MotorRecomendacionesInicio`).
- `interfaz/` — Pantallas SwiftUI (`pantallas/`), componentes reutilizables (`componentes/`), subsistema de reproducción VLC/PiP/pistas/siguiente episodio/reproductor externo (`reproductor/`) y tema visual (`tema/`).
- `inyeccion/` — Contenedor centralizado de dependencias (`ContenedorDependencias.swift`).
- `transmision/` — Descubrimiento y envío de contenido por Cast/AirPlay (`GestorCast.swift`).
- `utilidades/` — Configuración (`Constantes.swift`), idioma y formatos locales (`GestorIdioma.swift`), permiso explícito de almacenamiento (`GestorPermisoAlmacenamiento.swift`), notificaciones locales de descargas (`GestorNotificacionesDescargas.swift`), bloqueo de orientación (`GestorOrientacion.swift`) y monitor de red (`MonitorRed.swift`).
- `StreamCastAppTests/` — Target de pruebas unitarias `XCTest` (4 suites, 11 tests automatizados).

---

## 2. Configuración inicial (Claves de API fuera de Git)

Las credenciales de **TMDB** y **Supabase** no se versionan en Git (el archivo `StreamCastApp/Secretos.plist` está excluido en `.gitignore`).

Antes de compilar en un equipo nuevo:

1. Copia la plantilla incluida en el repositorio:
   ```bash
   cp StreamCastApp/Secretos.ejemplo.plist StreamCastApp/Secretos.plist
   ```
2. Edita `StreamCastApp/Secretos.plist` y rellena tus claves reales:
   - `TMDB_API_KEY`: clave v3 de The Movie Database.
   - `SUPABASE_URL`: URL del proyecto Supabase (por ejemplo, `https://<proyecto>.supabase.co`).
   - `SUPABASE_ANON_KEY`: clave pública/anon de Supabase.

*(También se admite inyectar estas mismas claves mediante variables de entorno del esquema en Xcode o CI.)*

---

## 3. Cómo ejecutar la aplicación

### En Xcode (Simulador o dispositivo físico)

1. Abre `StreamCastApp.xcodeproj` con **Xcode 15 o superior**.
2. Espera a que Swift Package Manager resuelva la dependencia `VLCKitSPM` (3.6.0).
3. Selecciona el esquema compartido **`StreamCastApp`** y el simulador (por ejemplo, **iPhone 17 Pro**, **iPhone 17e** o **iPad**) o tu dispositivo físico conectado.
4. Pulsa **Run (`⌘R`)**.

### Desde terminal (`xcodebuild`)

```bash
xcodebuild -project StreamCastApp.xcodeproj \
  -scheme StreamCastApp \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  build
```

---

## 4. Cómo ejecutar los tests automatizados (`XCTest`)

El proyecto incluye el target de pruebas unitarias **`StreamCastAppTests`** vinculado al esquema compartido `StreamCastApp`.

### Desde Xcode
- Pulsa **`⌘U`** (Product → Test) con un simulador de iOS seleccionado.

### Desde terminal
```bash
xcodebuild test \
  -project StreamCastApp.xcodeproj \
  -scheme StreamCastApp \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

### Cobertura de las 4 suites (11 tests unitarios)

1. **`PruebasReglasBusquedaCatalogo`** (3 tests): separación películas/series, catálogo de géneros por tipo y unicidad/validez de colecciones de Explorar.
2. **`PruebasAnalizadorYOrdenadorStreams`** (2 tests): extracción de calidad (4K/1080p), HDR, códec, audio/idioma y tamaño desde títulos de streams, y ordenación priorizando caché instantánea, español y resolución.
3. **`PruebasModeloElementoMedia`** (3 tests): identidad sin colisiones entre película y serie con igual ID, normalización de IDs TMDB y cálculo de progreso/rutas de póster en `EntidadMedia`.
4. **`PruebasPersistenciaYMockCatalogo`** (3 tests): pruebas de `BuscarContenido` inyectando un `ProtocoloRepositorioCatalogo` simulado (éxito y error de red), pruebas reales contra SQLite (`DaoMedia`) verificando aislamiento por cuenta y episodios vistos, y verificación de bloqueo de consulta de espacio/descargas sin permiso explícito de almacenamiento (`GestorPermisoAlmacenamiento`).

---

## 5. Localización bilingüe (ES / EN), Permiso de almacenamiento y Accesibilidad

- **Idiomas:** catálogo moderno de Xcode `StreamCastApp/Localizable.xcstrings` (312 cadenas en español e inglés, incluyendo 3 reglas de pluralización `one`/`other`) y selector en vivo en **Perfil → Idioma** (`Sistema`, `Español`, `English`), consultas dinámicas a TMDB, traducción en caché de títulos guardados (*Continuar viendo*, *Vistos*, *Mi Lista* y listas personalizadas) mediante `LocalizadorTitulosTmdb`, y formatos regionales de números, fechas y tamaños en `GestorIdioma.swift`.
- **Permiso explícito de almacenamiento:** `GestorPermisoAlmacenamiento` solicita consentimiento explícito antes de consultar el espacio libre del dispositivo o iniciar descargas offline; si se rechaza, no se muestra el almacenamiento disponible ni se permite descargar (configurable en cualquier momento desde **Perfil** y **Descargas**).
- **Accesibilidad:** etiquetas descriptivas localizadas (`.accessibilityLabel`) en todos los botones solo-icono y compatibilidad verificada con **Dynamic Type** en tamaño grande (`UICTContentSizeCategoryAccessibilityLarge`).

---

## 6. Checklist de verificación manual

- [x] **Casos de uso principales:** inicio de sesión/registro con Supabase, navegación por Inicio personalizado, Explorar/Búsqueda, Películas y Series con filtros, Detalle de película/serie/episodio, Mi Lista, Listas personalizadas, Vistos, Continuar viendo con reanudación exacta, Reproductor VLC con PiP/pistas/siguiente episodio/Cast y Descargas offline.
- [x] **Error de API / red:** gestión controlada sin cierres inesperados, vista de error con botón de reintento (`VistaSinConexion`) y respaldo automático en caché SQLite local.
- [x] **Modo offline:** detección en tiempo real mediante `MonitorRed` (`NWPathMonitor`) y reproducción de archivos descargados localmente desde `PantallaDescargas`.
- [x] **Reinicio de la app:** persistencia verificada de sesión y clave Real-Debrid en **Keychain**, así como favoritos, vistos, episodios vistos, progreso y descargas en **SQLite3** por cuenta.
- [x] **Permiso de notificaciones denegado:** manejo seguro sin bloqueos en `GestorNotificacionesDescargas` y acceso directo a los Ajustes de iOS desde `PantallaPerfil`.
- [x] **Múltiples tamaños de pantalla y texto grande:** comprobado visualmente en simulador en dos tamaños de iPhone (**iPhone 17 Pro** e **iPhone 17e**) y con tamaño de texto grande (**Accessibility Large / Dynamic Type**) sin textos cortados ni solapamientos.
