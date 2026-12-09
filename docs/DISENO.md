# Sistema de diseño: "Obra limpia"

## De dónde sale

Talachas es el pasaporte de oficio de un maestro: cada trabajo que el cliente confirma recibe un sello. La interfaz se apoya en tres cosas de ese mundo:

- **El flexómetro.** Su amarillo es el único acento de la marca. Aparece solo donde hay una acción principal (el botón que avanza) o algo elegido (pestaña, dirección principal, avance del perfil).
- **El sello de goma.** Es la única pieza expresiva y el único momento animado de la portada: cae sobre la ficha del maestro en la maqueta del hero. Cada sello gira y se desgasta distinto según su semilla (`lib/core/ui/sello.dart`).
- **La obra a pleno sol.** Contraste alto, objetivos táctiles de 48 dp o más y modo claro por omisión en el teléfono si el sistema no pide otra cosa.

## Paleta

Un solo acento, neutros de pizarra y estados semánticos sobrios. Se lee con `context.colores` (`lib/core/theme/app_colors.dart`), así cada pantalla responde al modo claro u oscuro sin condicionales.

| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `fondo` | `#FAFAFA` | `#0F172A` | Fondo de página |
| `fondoAlterno` | `#F4F6F8` | `#131C30` | Bandas alternas, paneles laterales |
| `superficie` | `#FFFFFF` | `#1E293B` | Fichas, hojas, diálogos, campos |
| `superficieAlta` | `#EEF1F4` | `#273449` | Esqueletos, deshabilitados |
| `borde` | `#E2E8F0` | `#334155` | Divisores de 1 px |
| `tinta` | `#0F172A` | `#F1F5F9` | Texto principal |
| `tintaSuave` | `#475569` | `#94A3B8` | Texto secundario |
| `acento` | `#F5B800` | `#F5B800` | Relleno del botón principal y de lo elegido |
| `primario` | `#8A5A00` | `#F5B800` | El acento en texto, íconos y foco |
| `sello` (éxito) | `#157A4A` | `#5CC98F` | Verificado |
| `alerta` | `#B4530A` | `#F29B55` | Pendiente de una acción |
| `peligro` | `#B42318` | `#F2837A` | Error, acciones destructivas |

El amarillo no alcanza contraste como texto sobre blanco; en modo claro el acento en texto baja a ocre (`primario`, 5.9:1). Es el mismo tono, no un segundo color. Texto sobre el amarillo: tinta, 10.4:1. Todos los pares de texto cumplen WCAG AA en ambos modos.

**Regla de rellenos:** en modo oscuro los rellenos se aclaran y el texto sobre ellos se oscurece (`sobrePrimario`). Una sola regla para chips, botones y pastillas.

## Tipografía

Una sola familia: **Archivo** (Omnibus-Type, Buenos Aires), una grotesca nacida para imprenta y pantalla, con cifras tabulares.

| Estilo | Tamaño / interlínea | Peso | Uso |
|---|---|---|---|
| displayLarge | 56 / 64 | 600 | Titular del hero en escritorio |
| displayMedium | 44 / 48 | 600 | Titular en tableta |
| displaySmall | 36 / 40 | 600 | Titular en móvil, panel de acceso |
| headlineLarge | 32 / 40 | 600 | Título de sección y de página |
| headlineMedium | 28 / 32 | 600 | Frase del buscador |
| headlineSmall | 24 / 32 | 600 | Título de diálogo y hoja |
| titleLarge | 21 / 28 | 600 | Título de bloque |
| titleMedium | 18 / 24 | 600 | Título de fila |
| bodyLarge | 18 / 28 | 400 | Bajadas y párrafos destacados |
| bodyMedium | 16 / 24 | 400 | Lectura |
| bodySmall | 14 / 20 | 400 | Ayudas y notas |
| labelLarge | 16 / 24 | 600 | Botones |

- Todas las interlíneas son múltiplos de 8.
- `AppTheme.cifras()` activa cifras tabulares: códigos de confirmación, porcentajes, pasos.
- Sin mayúsculas sostenidas ni tracking abierto en etiquetas. Las únicas mayúsculas son las del sello, porque así son los sellos de goma.

## Medidas (`lib/core/theme/tokens.dart`)

- **Retícula de 8 pt:** `Espacio.s1` (8) a `s16` (128). `s05` (4) solo para ajustes ópticos dentro de un control.
- **Márgenes laterales:** 24 en móvil, 32 en tableta, 48 en escritorio. Ancho máximo 1200; ancho de lectura 640.
- **Ritmo de sección:** 64 en móvil, 96 en escritorio.
- **Radios por jerarquía:** controles 8, fichas y diálogos 12, hojas inferiores 20, chips en cápsula.
- **Sin sombras:** bordes de 1 px. La banda "Para maestros" es la única superficie invertida.

## Reglas que hacen que no se vea genérico

| Regla | Lo que se evita |
|---|---|
| La búsqueda es una frase que se completa: "Busco un *plomero* en *Narvarte*" | Eslogan + caja de búsqueda + chips |
| La maqueta del hero usa los widgets reales (`TarjetaMaestro`, `Sello`) | Capturas falsas o ilustraciones de stock |
| "Cómo funciona" muestra un fragmento real de cada paso: foto con sello de ubicación, QR con su código, el sello | Tres íconos genéricos dentro de círculos |
| "Qué ofrecemos" se divide por a quién le sirve, en filas con divisores | Cuadrícula bento de tarjetas idénticas |
| Un solo movimiento no solicitado (el sello que cae); el resto responde a una acción | Entradas animadas en cada sección |
| Numeración solo donde hay secuencia real (pasos, onboarding) | 01 / 02 / 03 decorativos |
| Datos verificables en el texto (50 m, 48 horas, 90 días) | Promesas vagas ("seguro", "confiable") |
| Botones con el verbo de lo que pasa ("Guardar dirección", "Enviar enlace") | "Enviar", "Aceptar" |

## Piezas

- `Seccion`, `EncabezadoWeb`, `PieWeb`, `Marca` (`lib/core/ui/web/estructura_web.dart`): estructura de las páginas públicas.
- `BotonDescarga` / `mostrarOpcionesDescarga` (`lib/features/descarga`): APK o PWA en Android, pasos de Safari en iPhone, QR en escritorio.
- `MarcoAcceso`, `CampoContrasena` (requisitos que se marcan al escribir), `SelectorRol`, `ErrorFormulario` (`lib/features/auth/presentation/web`).
- `Sello`, `TarjetaMaestro`, `Avisos`, `Skeleton`, `SliverAdaptativo`: compartidos entre la app y la web.
