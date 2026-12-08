# Sistema de diseño: "Libreta de obra con sello"

## De dónde sale

Talachas es el pasaporte de oficio de un maestro: una libreta donde cada trabajo confirmado por el cliente recibe un sello. El diseño toma sus decisiones de ese mundo, no de una plantilla de app:

- **El sello de goma** es la única pieza llamativa. Aparece solo cuando hay una verificación real: en el trabajo confirmado, en el perfil público (con el número de trabajos) y en la tarjeta del directorio. Cada sello es distinto: el id del trabajo decide su giro (entre −3° y −11°) y el desgaste de la tinta, como pasa con un sello físico (`lib/core/ui/sello.dart`).
- **La rotulación de ferretería** inspira los títulos: *Big Shoulders Display*, una condensada de letrero.
- **El maestro usa la app a pleno sol, con guantes y con prisa.** Por eso el tema es claro, el texto de lectura usa *Atkinson Hyperlegible* (diseñada para personas con baja visión) y los objetivos táctiles miden 48 dp o más.

## Paleta

| Nombre | Hex | Uso |
|---|---|---|
| Cemento | `#EEF0EB` | Fondo |
| Papel | `#FFFFFF` | Fichas, hojas, diálogos |
| Grafito | `#1D2228` | Texto principal (16.1:1) |
| Plomo | `#56606A` | Texto secundario (6.5:1) |
| Añil | `#2141B5` | Acciones y enlaces (8.6:1) |
| Morado de sello | `#5B2B93` | Solo "verificado" (9.5:1) |
| Ladrillo | `#A63D17` | Sin conexión |

Todos los contrastes están medidos sobre papel y cumplen WCAG AA. El visor de cámara es la única pantalla oscura, para que la foto se vea sin reflejos.

## Tipografía

| Rol | Familia | Escala (1.25) |
|---|---|---|
| Títulos | Big Shoulders Display 800 | 25 / 31 / 39 / 49 / 61 |
| Lectura | Atkinson Hyperlegible 400/700 | 14 / 16 / 17 / 18 |

## Reglas que hacen que no se vea genérico

| Regla | Lo que se evita |
|---|---|
| Frases en tono de conversación ("Pedir cotización", "Escribir por WhatsApp") | Botones y etiquetas en MAYÚSCULAS con tracking abierto |
| La búsqueda es una frase que el visitante completa: "Busco un *plomero* en *Centro*" | Eslogan + caja de búsqueda + chips |
| Bordes de 1 px, sin sombras | La misma sombra gris bajo cada tarjeta |
| Radio según jerarquía: controles 4, fichas 12, chips en cápsula, hojas 20 | Un solo radio para todo |
| Metadatos con comas o en su propia línea | Cadenas `A · B · C` |
| Una sola pieza expresiva (el sello) | Franjas, degradados y decoración en cada sección |
| Movimiento solo como respuesta a una acción (Hero del avatar, sello al confirmar) | Entradas animadas en cada sección |

## Piezas

- `Sello`: verificación, con número opcional al centro. `Sello.vacio()` invita a conseguir el primero.
- `SliverAdaptativo`: lista en móvil y rejilla real en tableta o escritorio.
- `Avisos`: snackbars con color por tipo, ícono, vibración y región *live*.
- `TarjetaMaestro` / `AvatarMaestro` / `NombreMaestro`: con Hero hacia el perfil.

Tokens: `lib/core/theme/app_colors.dart`. Tema: `lib/core/theme/app_theme.dart`. Íconos: `tool/generar_iconos.ps1`.
