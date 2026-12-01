# (e) Control por mirada (experimental, PASO 5)

Es un modo **solo para Flutter web**, que viene **desactivado por defecto**. Se activa en *Ajustes → Control por mirada (experimental)* y permite activar un botón mirándolo durante 1,5 s. Con el modo apagado, la app se comporta igual que antes: `GazeTarget` devuelve el control tal cual y todos los tests anteriores siguen pasando.

## Qué funciona y qué está comprobado

| Parte | Estado |
|---|---|
| **Fuente de ratón con temblor simulado** | Funciona. Probada con pruebas automáticas y **en Chrome**, con eventos de puntero reales sobre la compilación web: bloqueo con borde y barra de progreso, activación, rearme tras navegar y el recorrido 3 completo (marcar las 3 casillas y ver «¡Compra completada!»). |
| **Cámara (MediaPipe con el método de EyeTrax)** | Probada por el grupo en un PC con cámara: funciona bastante bien, mejor que las otras dos opciones que se probaron (ver «Motor de la cámara»). La precisión no está medida. En Firefox con una cámara simulada está comprobado que carga la librería y el modelo, que procesa la imagen y que se apaga. La regresión da lo mismo que el cálculo de referencia con numpy (diferencia de 1e-10 px con datos sintéticos). |
| Calibración de 9 puntos × 5 clics y ajuste de bordes | Con vídeo simulado: se registran los 45 clics en los 9 puntos. |
| Estado «Esperando el permiso de la cámara…» | Cubierto por pruebas unitarias con una cámara simulada (`test/gaze_settings_test.dart`). En el navegador automatizado el permiso se denegaba solo, así que no se pudo ver el aviso de permiso. |

## Motor de la cámara

La mirada se estima en el navegador (`web/mediapipe_gaze.js`, usado desde `lib/gaze/mediapipe_source_web.dart`) copiando el método de [EyeTrax](https://github.com/ck-zhang/EyeTrax) (MIT):

1. [MediaPipe Face Landmarker](https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker) (Apache-2.0) da 478 puntos 3D de la cara, con los iris.
2. Se alinean con los ojos (origen entre las comisuras externas, eje x de una a otra, eje y hacia la frente) y se escalan por la distancia entre los ojos. Se toman 161 puntos de ojos, cejas y contorno y los 3 ángulos de la cabeza: 486 valores.
3. Se estandarizan y una regresión ridge lineal (α = 1), entrenada con la calibración, da el punto de la pantalla. Los fotogramas con parpadeo no se usan para aprender.
4. Un filtro «1 €» quita el temblor (no está en EyeTrax).

Diferencias con EyeTrax:
- **Calibración:** EyeTrax mira cada punto 1 s. Aquí, con 5 clics por punto, se aprende de todo lo visto entre un clic y el siguiente (hasta 1 s; el primer clic de cada punto, solo los últimos 0,3 s).
- **Datos sin variación:** las comisuras definen los ejes, así que sus coordenadas solo cambian por redondeo. La versión de scikit-learn probada las estandariza y amplifica ese ruido; aquí se tratan como constantes.

Se probaron otras dos opciones y se descartaron:
- **WebGazer.js 3.5.3** (GPL-3.0), la primera versión: funcionaba, pero costaba elegir entre botones próximos.
- **EyeTrax en Python**, con un programa aparte que enviaba la mirada a la app por un WebSocket local: funcionaba peor que la copia en el navegador y obligaba a instalar Python y a tener ese programa abierto.

## Parámetros (`lib/gaze/gaze_config.dart`)

| Parámetro | Valor | Qué hace |
|---|---|---|
| `muestrasSuavizado` | 12 | Media móvil de las últimas N muestras |
| `radioEntrada` | 100 px | Distancia máxima al rectángulo de un control para bloquearlo (el más cercano) |
| `radioSalida` | 200 px | Una vez bloqueado, solo se suelta si la mirada se aleja más de esto… |
| `tiempoGracia` | 400 ms | …durante más de este tiempo (histéresis). Mientras dura, el dwell se congela |
| `dwell` | 1500 ms | Tiempo con el control bloqueado para activarlo (por defecto). El progreso se reinicia al soltar o cambiar de control |
| `dwellMinimo` / `dwellMaximo` / `pasoDwell` | 1 / 3 / 0,5 s | Límites y paso del tiempo ajustable en Ajustes |
| `repetirSinSoltar` | `false` | Tras activar, no se repite hasta soltar el control |
| `ruidoRatonPorDefecto` | 30 px | Temblor simulado de la fuente de ratón (ajustable de 0 a 150 en Ajustes) |
| `ladoMinimoMirada` / `separacionMirada` | 88 / 72 px | Con el modo activo, tamaño mínimo de cada control y hueco entre vecinos (filas, casillas, −/+, barra inferior y diálogo) |
| `altoFilaMirada` / `separacionFilasMirada` | 96 / 160 px | Filas de las listas: unos 250 px entre centros |
| `ladoUnidadesMirada` / `separacionUnidadesMirada` | 112 / 200 px | −/+ centrados: lado y hueco máximo a cada lado del valor (448 px entre − y + en pantalla ancha) |
| `distanciaMinCm` / `distanciaMaxCm` | 50 / 70 cm | Distancia a la cámara recomendada |
| `margenDecision` | 24 px | Un control gana a otro si está más cerca por este margen; si ninguno gana, no se bloquea ninguno |
| `radioCambio` / `tiempoCambio` | 30 px / 400 ms | Mirando así a un vecino, pasa a ser el bloqueado |
| `anchoCarrilMirada` / `fraccionDesplazamiento` | 96 px / 0,7 | Botones «Subir» y «Bajar», y cuánto desplazan |

### Añadidos a la especificación (detectados al probar)

1. **Mirada estable antes de bloquear un control nuevo** (`bloquearSoloConMiradaEstable`).
   - **Problema:** al saltar con la vista de un control a otro, la media móvil «barre» los controles intermedios. Bloquea uno de ellos y, por la histéresis, ya no lo suelta. El test de widget del recorrido 2 abría «Pasta espagueti» al mirar «Aceite».
   - **Solución:** una muestra suelta a más de `radioSalida` de la media se descarta como valor atípico. Tres seguidas cuentan como salto y el suavizado se reinicia con ellas. Además, solo se bloquea con el buffer lleno y sus dos mitades coherentes.
2. **Rearme tras activar.**
   - **Problema:** en Chrome, al activar «Atrás» con la vista quieta, en la pantalla nueva se activaba solo el control que quedaba bajo la vista («Compra semanal»), y luego otra vez «Atrás».
   - **Solución:** tras una activación no se bloquea nada nuevo hasta que la mirada se aleja más de `radioEntrada` del punto de activación.
3. **Soltar enseguida un control que deja de verse.** Si un diálogo lo tapa o se cambia de pantalla, el control se suelta sin esperar la gracia.

4. **Paso directo a un control vecino** (cambia la regla inicial).
   - **Problema:** un control a menos de `radioSalida` del bloqueado no se alcanzaba sin apartar antes la vista, y mientras tanto podía activarse el que no se quería.
   - **Solución:** si un vecino está claramente más cerca, el dwell del bloqueado se congela; si se le mira durante `tiempoCambio`, pasa a ser el bloqueado. Entre dos sin ganador claro no se elige ninguno.
5. **«Subir» y «Bajar».** Con más separación cabe menos contenido y con la vista no se puede arrastrar la pantalla. Solo aparecen con el modo activo y si el contenido no cabe.

6. **Bordes y esquinas.**
   - **Problema:** con cámara no se acertaba en los bordes. La calibración no llegaba a ellos, las estimaciones fuera de la pantalla se descartaban por lejanas y la estimación se encogía hacia el centro.
   - **Solución:** los 9 puntos llegan a los bordes; después hay un ajuste de 5 puntos (centro y esquinas) que solo se miran y del que sale una corrección lineal por eje (`gaze_correction.dart`); lo que cae fuera cuenta como el borde; y en ventanas de al menos 600 px la app se aparta un 6 % a los lados y un 3 % arriba y abajo. **Comprobado con mirada simulada; con cámara real, pendiente.**
7. **Un solo arranque de la cámara a la vez.** Si se pide dos veces, se espera al primero; si se apaga mientras arranca, la cámara no se queda encendida.

8. **Filas más separadas.** Con cámara no se distinguían dos filas a 72 px. Un estudio con un sistema basado en WebGazer da una precisión de calibración de 100–150 px ([arXiv 2308.06035](https://arxiv.org/pdf/2308.06035), con participantes a 50–70 cm, buena luz y poca cabeza en movimiento), así que hay unos 250 px entre centros. El botón flotante de Mis listas pasa a la barra inferior.
9. **Distancia a la cámara.** Se estima con la separación entre los ojos (malla de MediaPipe) y se avisa si no está entre 50 y 70 cm. Es **aproximada**: supone una cámara de 65° y una separación media de 9 cm. Comprobada con puntos de cara simulados, no con una cara real. También se recuerda la distancia a la que se calibró.

10. **Tres modos de pulsar** (*Ajustes → Cómo se pulsan los botones*; los dos últimos necesitan la cámara):
    - **Mirar:** permanencia de 1,5 s por defecto, ajustable (ver punto 13).
    - **Mirar, con pausa:** ojos cerrados 0,8 s (`tiempoPausaOjos`) desactivan las pulsaciones y, repetido, las reactivan. Suena un pitido (grave al pausar, agudo al reanudar) porque con los ojos cerrados no se ve la pantalla, y aparece un aviso que también se anuncia.
    - **Doble parpadeo:** mirar no pulsa; dos parpadeos de hasta 0,45 s separados 0,6 s como mucho pulsan el botón que se miraba al empezar.

    Los ojos cerrados se detectan con la apertura de los párpados (malla de MediaPipe). La calibración mide los ojos de cada persona cerrados y mirando abajo, para no confundirlos. Con los ojos cerrados o recién abiertos se ignora la mirada. Si se pierde la cara, no cuenta. **Comprobado con ojos simulados; con personas, pendiente.** Puede no servir a quien parpadea de forma involuntaria o no controla los párpados: por eso «Mirar» sigue siendo el modo por defecto.

11. **Reajuste rápido: Ctrl + clic.** Si la mirada se descalibra un poco, se mira el puntero del ratón y se hace Ctrl + clic: la corrección se desplaza lo que falte. Ese clic no pulsa lo que haya debajo. Es un desplazamiento igual en toda la pantalla; si el error cambia según la zona, hay que calibrar. Necesita ratón y teclado, así que no sustituye a la calibración. **Comprobado con mirada simulada.**

12. **Pausa sin el foco de la página.**
    - **Problema:** al cambiar de ventana o de pestaña, la cámara seguía viendo los ojos y la mirada podía pulsar botones de la app sin querer.
    - **Solución:** si la página pierde el foco (otra ventana, otra pestaña, minimizar), no se activa nada, no cuentan los gestos de los ojos y la cámara deja de procesar la imagen. Sigue encendida para volver al instante. Si la app sigue a la vista, aparece el aviso «Mirada en pausa: la página no está activa. Haz clic en ella para seguir», que también se anuncia. Al volver se empieza de cero: el dwell y los gestos a medias no siguen. **Comprobado con mirada simulada.**

13. **Tiempo de mirada ajustable** (*Ajustes → Tiempo mirando para pulsar*), de 1 a 3 s en pasos de 0,5 s. Cada persona necesita un ritmo distinto: menos tiempo es más rápido pero pulsa más sin querer. Se cambia con dos botones, «Menos tiempo» y «Más tiempo», y no con un deslizador, para poder hacerlo también con la mirada. El valor se anuncia al cambiar. **Comprobado con pruebas automáticas.**

14. **La calibración se recuerda.** Al terminar una calibración que ha salido bien, se guarda en el navegador. La próxima vez que se enciende la cámara se recupera si la ventana tiene el mismo tamaño, y Ajustes lo indica. **Comprobado con pruebas automáticas** (guardar, recuperar, otro tamaño, datos dañados, olvidarla) y en el navegador la parte de exportar e importar el modelo; **con cámara real, pendiente.**

Son constantes o código aislado en `gaze_controller.dart` y tienen su prueba en `test/gaze_controller_test.dart`.

## Accesibilidad y seguridad

- **Desactivado por defecto.** El interruptor es un `SwitchListTile` de al menos 48 px y anuncia su estado (activado o desactivado).
- **Feedback visual sin depender solo del color.** El control bloqueado muestra un borde grueso (5 px, #0B4F9C) y una barra de progreso del dwell. Por defecto **no se dibuja ningún punto de mirada**; se puede activar un puntero rojo en Ajustes («Mostrar puntero de mirada»), que no recibe toques ni lo lee el lector.
- **Activar por mirada equivale a tocar.** `GazeTarget` llama a la misma función que `onPressed` y anuncia «Activado con la mirada: …» al lector de pantalla.
- **Privacidad.** Antes de encender la cámara aparece un diálogo que explica que el vídeo se procesa en el navegador, que no se graba, no se guarda y no sale del dispositivo. Además:
  - no se muestra el vídeo y de él no se guarda nada;
  - solo se guarda la calibración, en el `localStorage` de este navegador (unos números: el modelo de la regresión, la corrección de bordes, el umbral de ojos cerrados y la distancia). Se puede borrar con «Olvidar calibración guardada»;
  - al desactivar el modo, la cámara se apaga;
  - sin el foco de la página no se procesa la imagen;
  - solo se aprende de los clics de calibración, no de los movimientos del ratón.

  Que el vídeo no sale del dispositivo se debe a cómo está hecho: MediaPipe se ejecuta en el navegador y el código de la app no envía nada. No se ha auditado el tráfico de red.
- **Acciones destructivas.** Con la mirada, «Borrar lista» necesita dos pasos dentro del diálogo:
  1. La primera activación de «Sí, borrar» lo convierte en «Confirmar borrado» y lo anuncia.
  2. Hay que apartar la vista y volver a mirarlo.

  Con el dedo o el teclado basta una pulsación, porque el diálogo ya es la confirmación.
- **Más separación con el modo activo:** controles de al menos 88 px con 72 px entre vecinos. Un control que solo asoma por el borde no se puede bloquear hasta verse bien.

## Limitaciones

- **Solo web.** En Android o escritorio, Ajustes lo indica y el interruptor está deshabilitado.
- **Precisión limitada de la cámara.** Depende de la luz, la postura y la calibración. **No está medida**; por eso los controles son grandes y están separados.
- **«Subir»/«Bajar» no se repiten solos:** para repetir hay que apartar la vista y volver. En pantallas estrechas el carril quita ancho al contenido.
- **No se puede escribir con la mirada.** «Nueva lista» necesita un nombre, así que el recorrido 1 no se completa solo con la mirada.
- **La calibración guardada solo vale para el mismo tamaño de ventana.** Si cambia (otra pantalla, salir de pantalla completa…), no se usa y hay que calibrar otra vez. Tampoco detecta si cambian la postura o la luz: para eso está el reajuste con Ctrl + clic o calibrar de nuevo.
- **Licencias.** MediaPipe (`@mediapipe/tasks-vision` 1.2.3) es Apache-2.0; el método viene de EyeTrax (MIT), citado en `web/mediapipe_gaze.js`.
- **Descargas.** Con el modo apagado no se descarga nada. Al encender la cámara se descargan MediaPipe de jsDelivr (unos 15 MB, casi todo WebAssembly) y el modelo facial de Google (unos 3,6 MB). Al cargarse con `import()`, no se puede comprobar su integridad con SRI.
- **Sin el foco, la cámara sigue encendida** (no procesa la imagen) para volver al instante. Se apaga desactivando el modo.

## Cómo probarlo con `MouseGazeSource`

```bash
flutter build web --no-web-resources-cdn    # sin depender de la CDN de Google
cd build/web && python3 -m http.server 8765    # o: flutter run -d chrome
# abrir http://localhost:8765  (localhost cuenta como contexto seguro)
```

1. *Ajustes → Control por mirada (experimental)*: actívalo. La fuente por defecto es «Ratón con temblor simulado».
2. Deja el puntero **quieto** sobre un botón sin hacer clic. Unos 0,4 s después aparece el borde y la barra se llena; con el tiempo por defecto, a los 1,5 s se activa.
3. Sube «Temblor simulado» (por ejemplo, a 120 px) para ver que el objetivo no salta por el ruido.
4. Para pasar a un control vecino, muévete a él: el primero se congela y a los 0,4 s cambia.
5. Para probar la cámara: elige «Cámara», acepta el aviso y el permiso del navegador, y después pulsa *Calibrar (9 puntos)*. Sin calibrar no hay estimación.
6. Cambia a otra ventana o pestaña mientras miras un botón: no se pulsa. Al volver aparece de nuevo el borde y el dwell empieza de cero.

> Si recompilas, el navegador puede seguir usando el `main.dart.js` antiguo desde su caché. Me pasó al probar: usa una ventana privada o vacía la caché.

## Pruebas automáticas

| Archivo | Qué prueba |
|---|---|
| `test/gaze_controller_test.dart` | Bloqueo dentro del radio de entrada. El ruido de hasta 150 px no cambia el objetivo. Se suelta solo tras la gracia; un parpadeo no lo suelta. El dwell activa una vez, se reinicia al cambiar de objetivo y se congela en la gracia. Suavizado y valores atípicos, pausa, salto de la vista, rearme tras activar, y paso entre controles vecinos (cambio, congelado, vistazo breve, duda entre dos). |
| `test/gaze_correction_test.dart` | Corrección de una mirada encogida; datos no fiables; estimación fuera de la pantalla; margen; calibración hasta las cuatro esquinas. |
| `test/gaze_eyes_test.dart` | Ojos cerrados mantenidos, parpadeo normal, doble parpadeo, mirar abajo, pérdida de la cara, los tres modos y el reajuste con Ctrl + clic. |
| `test/gaze_settings_test.dart` | Desactivado por defecto; espera del permiso; permiso concedido tarde tras volver al ratón; fallo con motivo; apagado de la cámara; pausa sin el foco (controlador, gestos de los ojos y cámara); calibración guardada (se recupera con el mismo tamaño, no con otro, se ignora si está dañada y se puede olvidar). |
| `test/mejoras_test.dart` | Tiempo de mirada con «Menos/Más tiempo» y sus límites; con la mirada en escritorio, −/+ centrados y a más de 250 px del botón de abajo (además de imágenes, secciones y la ficha en dos columnas). |
| `test/gaze_widget_test.dart` | Activación desde Ajustes con aviso de privacidad y uso del ratón cuando no hay cámara; «Aumentar unidades» por mirada con su anuncio; recorrido 2 completo por mirada; «Borrar lista» en dos pasos; guías con el modo activo; sin el foco de la página no se pulsa nada y al volver el dwell empieza de cero; separación real en 6 pantallas (móvil y escritorio); recorrido 3 con temblor de casilla en casilla; «Subir»/«Bajar». |
