import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../gaze/gaze_config.dart';
import '../gaze/gaze_eyes.dart';
import '../gaze/gaze_settings.dart';
import '../gaze/gaze_target.dart';
import '../preferencias.dart';
import '../router.dart';
import '../theme.dart';
import '../widgets/avisos.dart';
import '../widgets/controles.dart';
import '../widgets/indicador_distancia.dart';
import '../widgets/pantalla_base.dart';

/// 7. Ajustes: idioma y tamaño de texto (se aplican al momento a toda la
/// app y se guardan en el navegador) y el control por mirada experimental
/// (solo web, desactivado por defecto).
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({super.key});

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  @override
  Widget build(BuildContext context) {
    return PantallaBase(
      titulo: tr('Ajustes', 'Settings'),
      botonIzquierdo: const BotonAtras(alternativa: Rutas.misListas),
      separacion: 0,
      contenido: [
        Subtitulo(tr('Idioma', 'Language')),
        const SizedBox(height: AppSizes.separacion),
        ListenableBuilder(
          listenable: preferencias,
          builder: (context, _) => _GrupoOpciones(
            opciones: {for (final i in Idioma.values) i.name: i.nombre},
            valor: preferencias.idioma.name,
            alCambiar: (v) => preferencias.idioma = Idioma.values.byName(v),
          ),
        ),
        const SizedBox(height: AppSizes.margen * 2),
        Subtitulo(tr('Tamaño de texto', 'Text size')),
        const SizedBox(height: AppSizes.separacion),
        ListenableBuilder(
          listenable: preferencias,
          builder: (context, _) => _GrupoOpciones(
            opciones: {for (final t in TamanoTexto.values) t.name: t.nombre},
            valor: preferencias.tamano.name,
            alCambiar: (v) =>
                preferencias.tamano = TamanoTexto.values.byName(v),
          ),
        ),
        const SizedBox(height: AppSizes.margen * 2),
        Subtitulo(tr('Control por mirada', 'Gaze control')),
        const SizedBox(height: AppSizes.separacion),
        ListenableBuilder(
          listenable: mirada,
          builder: (context, _) =>
              _SeccionMirada(alElegirCamara: () => _elegirCamara(context)),
        ),
      ],
    );
  }

  /// Antes de encender la cámara, aviso de privacidad (una vez).
  Future<void> _elegirCamara(BuildContext context) async {
    if (!mirada.privacidadAceptada) {
      final acepta = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr('Uso de la cámara', 'Camera use')),
          content: Text(
            tr(
              'Para estimar hacia dónde miras, la app usa la cámara con '
                  'MediaPipe. El vídeo se procesa solo en este navegador: no '
                  'se graba, no se guarda y no sale del dispositivo. Lo único '
                  'que se guarda, en este navegador, es la calibración (unos '
                  'números); puedes borrarla y desactivar la cámara cuando '
                  'quieras desde Ajustes.',
              'To estimate where you are looking, the app uses the camera '
                  'with MediaPipe. The video is processed only in this '
                  'browser: it is not recorded, not stored and never leaves '
                  'the device. The only thing stored, in this browser, is the '
                  'calibration (a few numbers); you can delete it and turn '
                  'the camera off at any time from Settings.',
            ),
          ),
          actionsOverflowButtonSpacing: AppSizes.separacion,
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(tr('Cancelar', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                tr('Aceptar y usar la cámara', 'Accept and use the camera'),
              ),
            ),
          ],
        ),
      );
      if (acepta != true) return;
      mirada.privacidadAceptada = true;
    }
    await mirada.usarFuente(FuenteMirada.camara);
  }
}

/// Interruptor, fuente de la mirada y ajustes de cada fuente.
class _SeccionMirada extends StatelessWidget {
  const _SeccionMirada({required this.alElegirCamara});

  final VoidCallback alElegirCamara;

  static Map<String, String> get _fuentes => {
    'raton': tr(
      'Ratón con temblor simulado (pruebas)',
      'Mouse with simulated tremor (testing)',
    ),
    'camara': tr('Cámara', 'Camera'),
  };

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final borde = RoundedRectangleBorder(
      side: const BorderSide(
        color: AppColors.bordeControles,
        width: AppSizes.bordeControl,
      ),
      borderRadius: BorderRadius.circular(AppSizes.radio),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!mirada.disponible) ...[
          Text(
            tr(
              'Solo disponible en la versión web (navegador).',
              'Only available in the web version (browser).',
            ),
            style: textos.bodySmall,
          ),
          const SizedBox(height: AppSizes.separacion),
        ],
        AnilloFoco(
          child: SwitchListTile(
            title: Text(
              tr(
                'Control por mirada (experimental)',
                'Gaze control (experimental)',
              ),
            ),
            subtitle: Text(
              tr(
                'Activa un botón mirándolo durante '
                    '${mirada.textoTiempoMirada}.',
                'Activates a button when you look at it for '
                    '${mirada.textoTiempoMirada}.',
              ),
            ),
            value: mirada.activo,
            onChanged: mirada.disponible ? mirada.activar : null,
            shape: borde,
          ),
        ),
        if (mirada.activo) ...[
          const SizedBox(height: AppSizes.margen),
          Text(
            tr('Fuente de la mirada', 'Gaze source'),
            style: textos.titleSmall,
          ),
          const SizedBox(height: AppSizes.separacion),
          _GrupoOpciones(
            opciones: _fuentes,
            // Mientras carga ya se ve marcada la que se ha elegido.
            valor: mirada.esperandoCamara
                ? FuenteMirada.camara.name
                : mirada.fuente.name,
            alCambiar: (v) => v == 'camara'
                ? alElegirCamara()
                : mirada.usarFuente(FuenteMirada.raton),
          ),
          if (mirada.esperandoCamara) ...[
            const SizedBox(height: AppSizes.separacion),
            // Estado de carga: se ve (indicador + texto) y se anuncia.
            RegionViva(
              mensaje: tr(
                'Esperando el permiso de la cámara. Mientras tanto se usa '
                    'el ratón.',
                'Waiting for camera permission. The mouse is used '
                    'meanwhile.',
              ),
              child: Row(
                children: [
                  const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                  const SizedBox(width: AppSizes.separacion),
                  Expanded(
                    child: Text(
                      tr(
                        'Esperando el permiso de la cámara… Mientras tanto '
                            'se usa el ratón.',
                        'Waiting for camera permission… The mouse is used '
                            'meanwhile.',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (mirada.motivoSinCamara != null) ...[
            const SizedBox(height: AppSizes.separacion),
            RegionViva(
              mensaje: tr(
                'No se puede usar la cámara: ${mirada.motivoSinCamara} '
                    'Se usa el ratón.',
                'The camera cannot be used: ${mirada.motivoSinCamara} '
                    'The mouse is used instead.',
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: AppColors.error),
                  const SizedBox(width: AppSizes.separacion),
                  Expanded(
                    child: Text(
                      tr(
                        'No se puede usar la cámara: '
                            '${mirada.motivoSinCamara} Se usa el ratón.',
                        'The camera cannot be used: '
                            '${mirada.motivoSinCamara} The mouse is used '
                            'instead.',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSizes.margen),
          Text(
            tr('Cómo se pulsan los botones', 'How buttons are pressed'),
            style: textos.titleSmall,
          ),
          const SizedBox(height: AppSizes.separacion),
          _GrupoOpciones(
            opciones: {for (final m in ModoMirada.values) m.name: m.nombre},
            ayudas: {for (final m in ModoMirada.values) m.name: m.ayuda},
            valor: mirada.modo.name,
            alCambiar: (v) => mirada.modo = ModoMirada.values.byName(v),
          ),
          if (mirada.modo.usaOjos) ...[
            const SizedBox(height: AppSizes.separacion),
            if (mirada.fuente == FuenteMirada.camara)
              ValueListenableBuilder(
                valueListenable: mirada.ojosCerrados,
                builder: (context, cerrados, _) => Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        cerrados ? Icons.visibility_off : Icons.visibility,
                      ),
                    ),
                    const SizedBox(width: AppSizes.separacion),
                    Expanded(
                      child: Text(
                        cerrados
                            ? tr(
                                'La cámara ve tus ojos: cerrados.',
                                'The camera sees your eyes: closed.',
                              )
                            : tr(
                                'La cámara ve tus ojos: abiertos.',
                                'The camera sees your eyes: open.',
                              ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Text(
                tr(
                  'Este modo necesita la cámara. Con el ratón se usa «Mirar».',
                  'This mode needs the camera. With the mouse, “Look” is '
                      'used.',
                ),
              ),
          ],
          if (mirada.modo != ModoMirada.dobleParpadeo) ...[
            const SizedBox(height: AppSizes.margen),
            Text(
              tr('Tiempo mirando para pulsar', 'Looking time to press'),
              style: textos.titleSmall,
            ),
            const SizedBox(height: AppSizes.separacion),
            const _AjusteTiempo(),
          ],
          const SizedBox(height: AppSizes.margen),
          AnilloFoco(
            child: SwitchListTile(
              title: Text(tr('Mostrar puntero de mirada', 'Show gaze pointer')),
              subtitle: Text(
                tr(
                  'Un punto rojo marca dónde estás mirando.',
                  'A red dot marks where you are looking.',
                ),
              ),
              value: mirada.mostrarPuntero,
              onChanged: (v) => mirada.mostrarPuntero = v,
              shape: borde,
            ),
          ),
          const SizedBox(height: AppSizes.margen),
          if (mirada.fuente == FuenteMirada.raton) ...[
            Text(
              tr(
                'Temblor simulado: ${mirada.ruidoRaton.round()} px',
                'Simulated tremor: ${mirada.ruidoRaton.round()} px',
              ),
              style: textos.titleSmall,
            ),
            Slider(
              value: mirada.ruidoRaton,
              max: 150,
              divisions: 15,
              label: '${mirada.ruidoRaton.round()} px',
              semanticFormatterCallback: (v) =>
                  tr('${v.round()} píxeles', '${v.round()} pixels'),
              onChanged: (v) => mirada.ruidoRaton = v,
            ),
          ] else ...[
            Text(
              tr(
                'Si la mirada se desvía: mira el puntero del ratón y, sin '
                    'dejar de mirarlo, haz Ctrl + clic. Sirve en cualquier '
                    'pantalla. Si se desvía distinto en cada zona, calibra de '
                    'nuevo.',
                'If the gaze drifts: look at the mouse pointer and, while '
                    'still looking at it, press Ctrl + click. It works on any '
                    'screen. If it drifts differently in each area, calibrate '
                    'again.',
              ),
            ),
            const SizedBox(height: AppSizes.margen),
            Text(
              tr('Distancia a la cámara', 'Distance to the camera'),
              style: textos.titleSmall,
            ),
            const IndicadorDistancia(),
            const SizedBox(height: AppSizes.margen),
            OutlinedButton.icon(
              onPressed: () => context.push(Rutas.calibracion),
              icon: const Icon(Icons.center_focus_strong),
              label: Text(tr('Calibrar (9 puntos)', 'Calibrate (9 points)')),
            ),
            if (mirada.hayCalibracionGuardada) ...[
              const SizedBox(height: AppSizes.separacion),
              Text(
                mirada.calibracionRecuperada
                    ? tr(
                        'Se está usando la calibración guardada en este '
                            'navegador.',
                        'The calibration saved in this browser is being used.',
                      )
                    : tr(
                        'Hay una calibración guardada en este navegador. Se '
                            'usa al encender la cámara si la ventana tiene el '
                            'mismo tamaño que al calibrar.',
                        'There is a calibration saved in this browser. It is '
                            'used when the camera is turned on if the window '
                            'has the same size as when calibrating.',
                      ),
              ),
              SizedBox(height: mirada.separacionBotones),
              GazeTarget(
                etiqueta: tr(
                  'Olvidar calibración guardada',
                  'Forget saved calibration',
                ),
                alActivar: mirada.olvidarCalibracion,
                child: OutlinedButton.icon(
                  onPressed: mirada.olvidarCalibracion,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(
                    tr(
                      'Olvidar calibración guardada',
                      'Forget saved calibration',
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ],
    );
  }
}

/// Tiempo mirando para pulsar, con «Menos tiempo» y «Más tiempo». Son
/// botones (no un deslizador) para que se puedan usar también con la mirada.
class _AjusteTiempo extends StatelessWidget {
  const _AjusteTiempo();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: mirada,
    builder: (context, _) => _botones(context),
  );

  Widget _botones(BuildContext context) {
    final actual = mirada.tiempoMirada;
    final menos = actual > GazeConfig.dwellMinimo
        ? () => mirada.tiempoMirada = actual - GazeConfig.pasoDwell
        : null;
    final mas = actual < GazeConfig.dwellMaximo
        ? () => mirada.tiempoMirada = actual + GazeConfig.pasoDwell
        : null;
    Widget boton(String texto, IconData icono, VoidCallback? alPulsar) =>
        GazeTarget(
          etiqueta: texto,
          alActivar: alPulsar,
          child: OutlinedButton.icon(
            onPressed: alPulsar,
            icon: Icon(icono),
            label: Text(texto),
          ),
        );
    return Wrap(
      spacing: mirada.separacionBotones,
      runSpacing: mirada.separacionBotones,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        boton(tr('Menos tiempo', 'Less time'), Icons.remove, menos),
        // Región viva: al cambiarlo se anuncia el valor nuevo.
        RegionViva(
          mensaje: tr(
            'Tiempo para pulsar: ${mirada.textoTiempoMirada}',
            'Time to press: ${mirada.textoTiempoMirada}',
          ),
          anunciarAlAparecer: false,
          child: Text(
            mirada.textoTiempoMirada,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        boton(tr('Más tiempo', 'More time'), Icons.add, mas),
      ],
    );
  }
}

/// Grupo de botones de opción con 8 px entre ellos y contorno de foco.
class _GrupoOpciones extends StatelessWidget {
  const _GrupoOpciones({
    required this.opciones,
    required this.valor,
    required this.alCambiar,
    this.ayudas = const {},
  });

  final Map<String, String> opciones;

  /// Explicación opcional de cada opción.
  final Map<String, String> ayudas;
  final String valor;
  final ValueChanged<String> alCambiar;

  @override
  Widget build(BuildContext context) {
    return RadioGroup<String>(
      groupValue: valor,
      onChanged: (v) {
        if (v != null) alCambiar(v);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, e) in opciones.entries.indexed) ...[
            if (i > 0) const SizedBox(height: AppSizes.separacion),
            AnilloFoco(
              child: RadioListTile<String>(
                value: e.key,
                title: Text(e.value),
                subtitle: ayudas[e.key] == null ? null : Text(ayudas[e.key]!),
                shape: RoundedRectangleBorder(
                  side: const BorderSide(
                    color: AppColors.bordeControles,
                    width: AppSizes.bordeControl,
                  ),
                  borderRadius: BorderRadius.circular(AppSizes.radio),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
