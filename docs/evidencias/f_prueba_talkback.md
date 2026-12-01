# (f) Prueba con TalkBack en un dispositivo real

Las pruebas automáticas comprueban el árbol semántico que Flutter entrega a Android. Esta hoja recoge lo que **TalkBack hace de verdad** con ese árbol: qué pronuncia, en qué orden y si anuncia los mensajes.

## Datos de la prueba

| Campo | Valor |
|---|---|
| Fecha | |
| Dispositivo | |
| Versión de Android | |
| Versión de TalkBack | |
| Voz / idioma | |
| APK | `build/app/outputs/flutter-apk/app-release.apk` (commit: ) |

> **Ojo con la versión de Android.** En Android 16 y posteriores no hay anuncios (`supportsAnnounce` es falso) y la app usa regiones vivas. En versiones anteriores usa `sendAnnouncement`. Lo que se oye cambia un poco (ver (d)): apuntad la versión.

## Preparación

1. Instalar el APK (permitir *orígenes desconocidos* si lo pide) o `adb install -r app-release.apk`.
2. Activar TalkBack: *Ajustes → Accesibilidad → TalkBack* (o mantener pulsadas las dos teclas de volumen 3 s si el atajo está activo).
3. Gestos que se usan: **deslizar a la derecha/izquierda** = siguiente/anterior elemento; **doble toque** = activar; **deslizar arriba/abajo** sobre un valor ajustable = subir/bajar; **deslizar abajo y luego a la izquierda** = Atrás.
4. Abrir la app y recorrer cada pantalla **solo con gestos**, sin mirar la pantalla si es posible.

Leyenda del resultado: ✅ como se esperaba · ⚠️ funciona pero con diferencias · ❌ no funciona.

## Recorrido 1: crear lista

| # | Acción | Se espera oír / que ocurra | Se oye | Resultado |
|---|---|---|---|---|
| 1.1 | Abrir la app | Pantalla de carga: un único botón «Continuar a Mis listas» | | |
| 1.2 | Doble toque | Se anuncia la pantalla «Mis listas» (h1 que nombra la ruta) | | |
| 1.3 | Recorrer con gestos | Cada lista como botón; al final «Añadir lista» | | |
| 1.4 | Doble toque en «Añadir lista» | Se anuncia «Nueva lista»; el campo de nombre se lee con su etiqueta una sola vez | | |
| 1.5 | Pulsar «Crear lista» con el campo vacío | «Error: Escribe un nombre para la lista.» (Android < 16) o «Escribe un nombre para la lista.» (Android 16+). **Solo una vez** | | |
| 1.6 | Tras el error | El foco **no** se ha movido | | |
| 1.7 | Escribir un nombre y pulsar «Crear lista» | «Hecho: Lista "…" creada.» y se abre la lista | | |

## Recorrido 2: añadir producto

| # | Acción | Se espera oír / que ocurra | Se oye | Resultado |
|---|---|---|---|---|
| 2.1 | En la lista, «+ Añadir producto» | Se anuncia la pantalla de búsqueda | | |
| 2.2 | Escribir en el buscador | Se anuncia el número de resultados al cambiar | | |
| 2.3 | Abrir un producto (p. ej. aceite) | Orden: Atrás → nombre (h1) → Marca → Formato → Precio → Descripción → Unidades (h2) → Disminuir unidades (deshabilitado) → Unidades 1 → Aumentar unidades → Mínimo: 1 unidad. → subtotal → Añadir a la lista. Ver tabla de (c) | | |
| 2.4 | Doble toque en «Aumentar unidades» | «2 unidades. Subtotal: …» **sin que el foco salga del botón** | | |
| 2.5 | Ir a «Unidades» y deslizar arriba/abajo | El valor sube/baja como un control deslizante | | |
| 2.6 | En 1 unidad, ir a «Disminuir unidades» | Se dice que está deshabilitado/atenuado | | |
| 2.7 | «Añadir a la lista» | «Hecho: Añadido a la lista: …» | | |
| 2.8 | Volver a la lista y oír la fila del producto | «…, N unidades a X € cada una, subtotal Y €» (no «N por X») | | |
| 2.9 | Añadir un producto que ya está | «Aviso: "…" ya está en la lista…» y se abre su ficha | | |

## Recorrido 3: hacer la compra

| # | Acción | Se espera oír / que ocurra | Se oye | Resultado |
|---|---|---|---|---|
| 3.1 | En la lista, «Terminar lista» | Se anuncia «Modo compra. Marca cada producto cuando lo cojas.» | | |
| 3.2 | Recorrer | Atrás → nombre (h1) → Modo compra (h2) → instrucción → «0 de N marcados» → casillas → Salir del modo compra | | |
| 3.3 | Doble toque en una casilla | Se dice «marcada» con el nombre y los detalles en un único elemento (no «casilla» y el nombre por separado) | | |
| 3.4 | Marcar todas | «¡Compra completada! Has marcado los N productos.» y aparece «Volver a Mis listas» | | |
| 3.5 | En una lista vacía | «Terminar lista» se lee como deshabilitado | | |

## Otros puntos

| # | Comprobación | Se espera | Resultado / notas |
|---|---|---|---|
| 4.1 | Iconos decorativos (flechas «›») | No se leen | |
| 4.2 | Borrar lista | Pide confirmación con un diálogo; el foco va al diálogo | |
| 4.3 | Gesto Atrás del sistema | Vuelve a la pantalla anterior y se anuncia su título | |
| 4.4 | Fuente al máximo (*Ajustes → Accesibilidad → Tamaño de fuente*) + TalkBack | Todo se puede alcanzar con gestos; no se corta nada | |
| 4.5 | Ajustes → Control por mirada | Se indica que solo está disponible en web y el interruptor está deshabilitado | |

## Problemas encontrados

| # | Pantalla | Qué pasa | Gravedad | Corregido en |
|---|---|---|---|---|
| 1 | Ajustes (y en general, todas) | TalkBack dejaba la voz elegida por el usuario y pasaba a la voz española por defecto. Causa: en Android, Flutter marca cada texto con el idioma de la app y la app solo indicaba «es», sin región, así que TalkBack pedía la voz por defecto de «es» al motor de voz | Media: se entiende, pero cambia la voz a la que está acostumbrado el usuario | La app usa el idioma del sistema con su región (p. ej. es-MX) si coincide con el idioma elegido (`Preferencias.localeConRegion`, `ajustes_test.dart`). **Pendiente de confirmar en el móvil** |
| | | | | |

## Conclusión

<!-- Resumen en 2-3 frases: qué funciona igual que en los tests y qué diferencias hay en el dispositivo. -->
