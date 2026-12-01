// Control por mirada (experimental) con MediaPipe Face Landmarker.
//
// Copia en el navegador del método de EyeTrax
// (https://github.com/ck-zhang/EyeTrax, MIT, src/eyetrax/gaze.py,
// constants.py y models/ridge.py):
//  - MediaPipe da 478 puntos 3D de la cara (con los iris);
//  - se alinean con los ojos (origen entre las comisuras externas, eje x de
//    una a otra, eje y hacia la frente) y se escalan por la distancia entre
//    los ojos; se toman 161 puntos de ojos, cejas y contorno, y los ángulos de
//    la cabeza (486 valores);
//  - se estandarizan y una regresión ridge lineal (alfa = 1), entrenada con
//    la calibración, da el punto de la pantalla;
//  - los fotogramas con parpadeo no se usan para aprender.
// Además (no está en EyeTrax) un filtro «1 €» quita el temblor.
//
// Este archivo es pequeño y no descarga nada hasta que se llama a start():
// entonces se descargan la librería (jsDelivr) y el modelo facial (Google).
// El vídeo se procesa en el navegador y no sale del dispositivo.
//
// Lo usa lib/gaze/mediapipe_source_web.dart a través de window.mirMediaPipe.
(function () {
  'use strict';

  const VERSION = '1.2.3';
  const LIBRERIA =
    `https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@${VERSION}/vision_bundle.mjs`;
  const WASM =
    `https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@${VERSION}/wasm`;
  const MODELO =
    'https://storage.googleapis.com/mediapipe-models/face_landmarker/' +
    'face_landmarker/float16/1/face_landmarker.task';

  // Calibración. EyeTrax deja 1 s para llevar la vista al punto y aprende
  // durante 1 s. Aquí se hacen 5 clics por punto: el primero aprende solo de
  // lo último (la vista puede venir de otro punto) y los demás, de todo lo
  // visto desde el clic anterior.
  const VENTANA_PRIMER_CLIC_MS = 300;
  const VENTANA_CLIC_MS = 1000;
  const MINIMO_MUESTRAS = 20;
  const MINIMO_PUNTOS = 4;
  const MAXIMO_MUESTRAS = 1500; // entrenar con 1500 tarda ~0,4 s
  const ALFA_RIDGE = 1.0; // como en EyeTrax (Ridge de scikit-learn)
  // Parpadeo como en EyeTrax: por debajo del 80 % de la apertura media.
  const HISTORIAL_APERTURA = 50;
  const MINIMO_HISTORIAL = 15;
  const RATIO_PARPADEO = 0.8;
  const UMBRAL_PARPADEO_INICIAL = 0.2;
  // Filtro 1 €: menos temblor con la vista quieta, poco retraso al moverla.
  const FILTRO = { minCutoff: 1.0, beta: 0.004, dCutoff: 1.0 };
  // Sin cara durante este tiempo, la distancia deja de valer.
  const CARA_PERDIDA_MS = 300;

  // Puntos de la malla que usa EyeTrax (constants.py).
  const OJO_IZQUIERDO = [
    107, 66, 105, 63, 70, 55, 65, 52, 53, 46,
    468, 469, 470, 471, 472, 133, 33,
    173, 157, 158, 159, 160, 161, 246,
    155, 154, 153, 145, 144, 163, 7,
    243, 190, 56, 28, 27, 29, 30, 247,
    130, 25, 110, 24, 23, 22, 26, 112,
    244, 189, 221, 222, 223, 224, 225, 113,
    226, 31, 228, 229, 230, 231, 232, 233,
    193, 245, 128, 121, 120, 119, 118, 117,
    111, 35, 124, 143, 156,
  ];
  const OJO_DERECHO = [
    336, 296, 334, 293, 300, 285, 295, 282, 283, 276,
    473, 476, 475, 474, 477, 362, 263,
    398, 384, 385, 386, 387, 388, 466,
    382, 381, 380, 374, 373, 390, 249,
    463, 414, 286, 258, 257, 259, 260, 467,
    359, 255, 339, 254, 253, 252, 256, 341,
    464, 413, 441, 442, 443, 444, 445, 342,
    446, 261, 448, 449, 450, 451, 452, 453,
    417, 465, 357, 350, 349, 348, 347, 346,
    340, 265, 353, 372, 383,
  ];
  const COMUNES = [4, 10, 151, 9, 152, 234, 454, 58, 288];
  const PUNTOS = [...OJO_IZQUIERDO, ...OJO_DERECHO, ...COMUNES];

  let landmarker = null;
  let video = null;
  let stream = null;
  let bucle = 0;
  let ultimoTiempoVideo = -1;
  let escuchador = null;
  let arrancando = null;
  let pausada = false; // la página no tiene el foco: no se procesa nada

  let recientes = []; // { t, f, usado } fotogramas recientes sin parpadeo
  let historialApertura = [];
  let muestras = []; // { f, x, y } para entrenar
  let puntosCalibrados = new Set();
  let modelo = null; // { media, escala, wx, wy, bx, by }
  let entrenoPendiente = 0;
  let filtroX = null;
  let filtroY = null;
  let separacionOjos = null;
  let ultimaCara = 0;

  // ---------------------------------------------------------------- Filtro

  function filtroUnEuro() {
    let xPrev = null;
    let dxPrev = 0;
    let tPrev = 0;
    const alfa = (corte, dt) => {
      const tau = 1 / (2 * Math.PI * corte);
      return 1 / (1 + tau / dt);
    };
    return (x, t) => {
      if (xPrev === null) {
        xPrev = x;
        tPrev = t;
        return x;
      }
      const dt = Math.max((t - tPrev) / 1000, 1e-3);
      tPrev = t;
      const dx = (x - xPrev) / dt;
      const aD = alfa(FILTRO.dCutoff, dt);
      dxPrev = aD * dx + (1 - aD) * dxPrev;
      const corte = FILTRO.minCutoff + FILTRO.beta * Math.abs(dxPrev);
      const a = alfa(corte, dt);
      xPrev = a * x + (1 - a) * xPrev;
      return xPrev;
    };
  }

  // ------------------------------------------------------- Características

  // Alto entre ancho del ojo, media de los dos, en píxeles del vídeo: es la
  // apertura que esperan los umbrales de lib/gaze/gaze_eyes.dart.
  function apertura(lm, w, h) {
    const d = (a, b) => Math.hypot((lm[a].x - lm[b].x) * w, (lm[a].y - lm[b].y) * h);
    const ojo = (fuera, dentro, arriba, abajo) => {
      const ancho = d(fuera, dentro);
      return ancho === 0 ? 0 : d(arriba, abajo) / ancho;
    };
    return (ojo(33, 133, 159, 145) + ojo(263, 362, 386, 374)) / 2;
  }

  function parpadeo(ap) {
    historialApertura.push(ap);
    if (historialApertura.length > HISTORIAL_APERTURA) historialApertura.shift();
    const umbral = historialApertura.length >= MINIMO_HISTORIAL
      ? RATIO_PARPADEO *
        historialApertura.reduce((a, b) => a + b, 0) / historialApertura.length
      : UMBRAL_PARPADEO_INICIAL;
    return ap < umbral;
  }

  const resta = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
  const punto = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const unitario = (a) => {
    const n = Math.hypot(a[0], a[1], a[2]) + 1e-9;
    return [a[0] / n, a[1] / n, a[2] / n];
  };
  const cruz = (a, b) => [
    a[1] * b[2] - a[2] * b[1],
    a[2] * b[0] - a[0] * b[2],
    a[0] * b[1] - a[1] * b[0],
  ];

  // EyeTrax, extract_features(): coordenadas normalizadas de MediaPipe.
  function caracteristicas(lm) {
    const p = (i) => [lm[i].x, lm[i].y, lm[i].z];
    const izq = p(33);
    const der = p(263);
    const centro = [(izq[0] + der[0]) / 2, (izq[1] + der[1]) / 2, (izq[2] + der[2]) / 2];
    const ex = unitario(resta(der, izq));
    const haciaArriba = unitario(resta(p(10), centro));
    const k = punto(haciaArriba, ex);
    const ey = unitario([
      haciaArriba[0] - k * ex[0],
      haciaArriba[1] - k * ex[1],
      haciaArriba[2] - k * ex[2],
    ]);
    const ez = unitario(cruz(ex, ey));
    const distanciaOjos = Math.hypot(der[0] - izq[0], der[1] - izq[1], der[2] - izq[2]);
    const escala = distanciaOjos > 1e-7 ? 1 / distanciaOjos : 1;
    const f = new Float64Array(PUNTOS.length * 3 + 3);
    PUNTOS.forEach((i, n) => {
      const v = resta(p(i), centro);
      f[3 * n] = punto(ex, v) * escala;
      f[3 * n + 1] = punto(ey, v) * escala;
      f[3 * n + 2] = punto(ez, v) * escala;
    });
    // R = [ex ey ez] por columnas: R[1][0] = ex.y, R[2][0] = ex.z...
    const m = PUNTOS.length * 3;
    f[m] = Math.atan2(ex[1], ex[0]); // giro (yaw en EyeTrax)
    f[m + 1] = Math.atan2(-ex[2], Math.hypot(ey[2], ez[2])); // pitch
    f[m + 2] = Math.atan2(ey[2], ez[2]); // roll
    return f;
  }

  // -------------------------------------------------------------- Regresión

  // Resuelve A·x = b con A simétrica definida positiva (Cholesky). A se
  // sobrescribe. A es d×d en un Float64Array por filas.
  function cholesky(A, d, bs) {
    for (let j = 0; j < d; j++) {
      let s = A[j * d + j];
      for (let k = 0; k < j; k++) s -= A[j * d + k] * A[j * d + k];
      const ljj = Math.sqrt(Math.max(s, 1e-12));
      A[j * d + j] = ljj;
      for (let i = j + 1; i < d; i++) {
        let t = A[i * d + j];
        for (let k = 0; k < j; k++) t -= A[i * d + k] * A[j * d + k];
        A[i * d + j] = t / ljj;
      }
    }
    return bs.map((b) => {
      const y = Float64Array.from(b);
      for (let i = 0; i < d; i++) {
        let t = y[i];
        for (let k = 0; k < i; k++) t -= A[i * d + k] * y[k];
        y[i] = t / A[i * d + i];
      }
      for (let i = d - 1; i >= 0; i--) {
        let t = y[i];
        for (let k = i + 1; k < d; k++) t -= A[k * d + i] * y[k];
        y[i] = t / A[i * d + i];
      }
      return y;
    });
  }

  // StandardScaler + Ridge(alpha=1) de scikit-learn: con los datos centrados,
  // el término independiente es la media de los objetivos.
  function entrenar() {
    entrenoPendiente = 0;
    const n = muestras.length;
    if (n < MINIMO_MUESTRAS || puntosCalibrados.size < MINIMO_PUNTOS) {
      modelo = null;
      return;
    }
    const d = muestras[0].f.length;
    const media = new Float64Array(d);
    const escala = new Float64Array(d);
    let mx = 0;
    let my = 0;
    for (const s of muestras) {
      for (let j = 0; j < d; j++) media[j] += s.f[j];
      mx += s.x;
      my += s.y;
    }
    for (let j = 0; j < d; j++) media[j] /= n;
    mx /= n;
    my /= n;
    for (const s of muestras) {
      for (let j = 0; j < d; j++) escala[j] += (s.f[j] - media[j]) ** 2;
    }
    for (let j = 0; j < d; j++) {
      const v = Math.sqrt(escala[j] / n);
      // Sin variación real (p. ej. las comisuras, que definen los ejes, solo
      // cambian por redondeo): como las constantes en scikit-learn. Si no, se
      // amplificaría el ruido de redondeo.
      escala[j] = v > 1e-8 ? v : 1;
    }
    const X = muestras.map((s) => {
      const z = new Float64Array(d);
      for (let j = 0; j < d; j++) z[j] = (s.f[j] - media[j]) / escala[j];
      return z;
    });
    const ty = muestras.map((s) => [s.x - mx, s.y - my]);
    let wx;
    let wy;
    if (n >= d) {
      // Forma primal: (XᵀX + αI) w = Xᵀy.
      const A = new Float64Array(d * d);
      const bx = new Float64Array(d);
      const by = new Float64Array(d);
      X.forEach((z, r) => {
        for (let i = 0; i < d; i++) {
          const zi = z[i];
          if (zi === 0) continue;
          bx[i] += zi * ty[r][0];
          by[i] += zi * ty[r][1];
          for (let j = i; j < d; j++) A[i * d + j] += zi * z[j];
        }
      });
      for (let i = 0; i < d; i++) {
        for (let j = 0; j < i; j++) A[i * d + j] = A[j * d + i];
        A[i * d + i] += ALFA_RIDGE;
      }
      [wx, wy] = cholesky(A, d, [bx, by]);
    } else {
      // Forma dual (menos muestras que datos): w = Xᵀ (XXᵀ + αI)⁻¹ y.
      const K = new Float64Array(n * n);
      for (let i = 0; i < n; i++) {
        for (let j = i; j < n; j++) {
          let t = 0;
          for (let k = 0; k < d; k++) t += X[i][k] * X[j][k];
          K[i * n + j] = t;
          K[j * n + i] = t;
        }
        K[i * n + i] += ALFA_RIDGE;
      }
      const [ax, ay] = cholesky(K, n, [ty.map((t) => t[0]), ty.map((t) => t[1])]);
      wx = new Float64Array(d);
      wy = new Float64Array(d);
      for (let i = 0; i < n; i++) {
        for (let k = 0; k < d; k++) {
          wx[k] += ax[i] * X[i][k];
          wy[k] += ay[i] * X[i][k];
        }
      }
    }
    modelo = { media, escala, wx, wy, bx: mx, by: my };
    filtroX = filtroUnEuro();
    filtroY = filtroUnEuro();
  }

  function predecir(f) {
    let x = modelo.bx;
    let y = modelo.by;
    for (let j = 0; j < f.length; j++) {
      const z = (f[j] - modelo.media[j]) / modelo.escala[j];
      x += z * modelo.wx[j];
      y += z * modelo.wy[j];
    }
    return [x, y];
  }

  // ------------------------------------------------------------------ Bucle

  function fotograma() {
    bucle = requestAnimationFrame(fotograma);
    if (pausada || !landmarker || !video || video.readyState < 2) return;
    if (video.currentTime === ultimoTiempoVideo) return;
    ultimoTiempoVideo = video.currentTime;
    const ahora = performance.now();
    let r;
    try {
      r = landmarker.detectForVideo(video, ahora);
    } catch (e) {
      return;
    }
    const caras = r && r.faceLandmarks;
    if (!caras || caras.length === 0 || caras[0].length < 478) {
      avisar(null, null, null);
      return;
    }
    const lm = caras[0];
    const w = video.videoWidth;
    const h = video.videoHeight;
    ultimaCara = ahora;
    separacionOjos = Math.hypot((lm[33].x - lm[263].x) * w, (lm[33].y - lm[263].y) * h);
    const ap = apertura(lm, w, h);
    const f = caracteristicas(lm);
    if (!parpadeo(ap)) {
      recientes.push({ t: ahora, f, usado: false });
    }
    while (recientes.length && ahora - recientes[0].t > VENTANA_CLIC_MS) {
      recientes.shift();
    }
    if (!modelo) {
      avisar(null, null, ap);
      return;
    }
    const [x, y] = predecir(f);
    avisar(filtroX(x, ahora), filtroY(y, ahora), ap);
  }

  function avisar(x, y, ap) {
    if (escuchador) escuchador(x, y, ap);
  }

  // ------------------------------------------------------------------- API

  // Cada arranque o parada cambia la sesión. Un arranque que termina tras
  // una parada apaga lo suyo (cámara, modelo) y no toca lo de otra sesión.
  let sesion = 0;

  async function arrancar(mia) {
    let miStream = null;
    let miVideo = null;
    let lm = null;
    const vigente = () => {
      if (mia !== sesion) throw new Error('Cancelado: se ha apagado la cámara');
    };
    try {
      const { FaceLandmarker, FilesetResolver } = await import(LIBRERIA);
      vigente();
      miStream = await navigator.mediaDevices.getUserMedia({
        video: { width: { ideal: 640 }, height: { ideal: 480 }, facingMode: 'user' },
        audio: false,
      });
      vigente();
      miVideo = document.createElement('video');
      miVideo.setAttribute('playsinline', '');
      miVideo.muted = true;
      // Fuera de la vista pero «visible», para que el navegador decodifique.
      Object.assign(miVideo.style, {
        position: 'fixed', left: '0', top: '0', width: '2px', height: '2px',
        opacity: '0', pointerEvents: 'none',
      });
      miVideo.srcObject = miStream;
      document.body.appendChild(miVideo);
      await miVideo.play();
      vigente();
      const ficheros = await FilesetResolver.forVisionTasks(WASM);
      vigente();
      const opciones = (delegate) => ({
        baseOptions: { modelAssetPath: MODELO, delegate },
        runningMode: 'VIDEO',
        numFaces: 1,
      });
      try {
        lm = await FaceLandmarker.createFromOptions(ficheros, opciones('GPU'));
      } catch (e) {
        vigente();
        lm = await FaceLandmarker.createFromOptions(ficheros, opciones('CPU'));
      }
      vigente();
    } catch (e) {
      if (miStream) miStream.getTracks().forEach((t) => t.stop());
      if (miVideo) miVideo.remove();
      if (lm) {
        try { lm.close(); } catch (_) { /* ya cerrado */ }
      }
      throw e;
    }
    stream = miStream;
    video = miVideo;
    landmarker = lm;
    ultimoTiempoVideo = -1;
    bucle = requestAnimationFrame(fotograma);
  }

  function apagar() {
    cancelAnimationFrame(bucle);
    bucle = 0;
    if (stream) stream.getTracks().forEach((t) => t.stop());
    stream = null;
    if (video) video.remove();
    video = null;
    if (landmarker) {
      try { landmarker.close(); } catch (e) { /* ya cerrado */ }
    }
    landmarker = null;
    recientes = [];
    historialApertura = [];
    separacionOjos = null;
  }

  window.mirMediaPipe = {
    // Arranca cámara y modelo. listener(x, y, apertura): x e y son null si
    // aún no hay calibración o no se ve la cara; apertura es null sin cara.
    start(listener) {
      escuchador = listener;
      if (landmarker) return Promise.resolve();
      if (!arrancando) {
        const mia = ++sesion;
        arrancando = arrancar(mia)
          .catch((e) => {
            // El nombre (NotAllowedError…) se usa en Dart para el mensaje.
            throw new Error(`${(e && e.name) || 'Error'}: ${(e && e.message) || e}`);
          })
          .finally(() => {
            if (mia === sesion) arrancando = null;
          });
      }
      return arrancando;
    },
    // Sin el foco no se procesa la imagen. Al volver, se empieza de cero:
    // nada de lo visto antes cuenta para la calibración ni para el filtro.
    pause(valor) {
      pausada = !!valor;
      recientes = [];
      filtroX = filtroUnEuro();
      filtroY = filtroUnEuro();
    },
    stop() {
      escuchador = null;
      sesion++;
      arrancando = null;
      apagar();
    },
    // Calibración como texto, para guardarla en el navegador (localStorage):
    // solo el modelo (unos números), nada de imagen.
    exportCalibration() {
      if (!modelo) return null;
      return JSON.stringify({
        v: 1,
        media: Array.from(modelo.media),
        escala: Array.from(modelo.escala),
        wx: Array.from(modelo.wx),
        wy: Array.from(modelo.wy),
        bx: modelo.bx,
        by: modelo.by,
      });
    },
    importCalibration(texto) {
      try {
        const d = JSON.parse(texto);
        const n = PUNTOS.length * 3 + 3;
        const ok = (a) => Array.isArray(a) && a.length === n &&
          a.every((x) => Number.isFinite(x));
        if (d.v !== 1 || !ok(d.media) || !ok(d.escala) || !ok(d.wx) ||
          !ok(d.wy) || !Number.isFinite(d.bx) || !Number.isFinite(d.by)) {
          return false;
        }
        modelo = {
          media: Float64Array.from(d.media),
          escala: Float64Array.from(d.escala),
          wx: Float64Array.from(d.wx),
          wy: Float64Array.from(d.wy),
          bx: d.bx,
          by: d.by,
        };
        filtroX = filtroUnEuro();
        filtroY = filtroUnEuro();
        return true;
      } catch (e) {
        return false;
      }
    },
    clearCalibration() {
      clearTimeout(entrenoPendiente);
      entrenoPendiente = 0;
      muestras = [];
      puntosCalibrados = new Set();
      modelo = null;
    },
    recordCalibration(x, y) {
      const clave = `${Math.round(x)},${Math.round(y)}`;
      const ventana = puntosCalibrados.has(clave)
        ? VENTANA_CLIC_MS : VENTANA_PRIMER_CLIC_MS;
      const ahora = performance.now();
      for (const r of recientes) {
        if (r.usado || ahora - r.t > ventana) continue;
        r.usado = true;
        muestras.push({ f: r.f, x, y });
      }
      if (muestras.length > MAXIMO_MUESTRAS) {
        muestras.splice(0, muestras.length - MAXIMO_MUESTRAS);
      }
      puntosCalibrados.add(clave);
      // Entrenar cuesta unas décimas: se espera a que acabe la racha de clics.
      clearTimeout(entrenoPendiente);
      entrenoPendiente = setTimeout(entrenar, 400);
    },
    get eyeSeparationPx() {
      return performance.now() - ultimaCara > CARA_PERDIDA_MS
        ? null : separacionOjos;
    },
    get videoWidth() {
      return video ? video.videoWidth : null;
    },
  };
})();
