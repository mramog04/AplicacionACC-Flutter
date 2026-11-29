// Control por mirada (experimental) con MediaPipe Face Landmarker.
//
// Sigue la idea de EyeTrax (https://github.com/ck-zhang/EyeTrax), pero en el
// navegador: MediaPipe da los puntos de la cara y de los iris y la pose de la
// cabeza; de ahí se sacan unas pocas características y una regresión ridge
// (polinómica de grado 2), entrenada con los clics de la calibración, las
// convierte en un punto de la pantalla. Un filtro «1 €» quita el temblor.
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

  // Calibración: con cada clic se aprenden los fotogramas de este último
  // intervalo (la vista ya está en el punto).
  const VENTANA_CLIC_MS = 300;
  const MINIMO_MUESTRAS = 20;
  const MINIMO_PUNTOS = 4;
  // Regularización (por muestra) de la regresión ridge.
  const LAMBDA = 0.02;
  // Por debajo de esta apertura (alto / ancho del ojo) el ojo está casi
  // cerrado y el iris no vale para aprender.
  const APERTURA_MINIMA = 0.12;
  // Filtro 1 €: menos temblor con la vista quieta, poco retraso al moverla.
  const FILTRO = { minCutoff: 1.0, beta: 0.004, dCutoff: 1.0 };
  // Sin cara durante este tiempo, la distancia deja de valer.
  const CARA_PERDIDA_MS = 300;

  // Índices de la malla de MediaPipe (478 puntos con los iris).
  const OJO_DER = { fuera: 33, dentro: 133, arriba: 159, abajo: 145, iris: 468 };
  const OJO_IZQ = { fuera: 263, dentro: 362, arriba: 386, abajo: 374, iris: 473 };

  let landmarker = null;
  let video = null;
  let stream = null;
  let bucle = 0;
  let ultimoTiempoVideo = -1;
  let escuchador = null;
  let arrancando = null;

  let recientes = []; // { t, f } fotogramas recientes con características
  let muestras = []; // { f, x, y } para entrenar
  let puntosCalibrados = new Set();
  let modelo = null; // { media, desv, wx, wy }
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

  function apertura(p, ojo) {
    const ancho = Math.hypot(p[ojo.fuera].x - p[ojo.dentro].x,
      p[ojo.fuera].y - p[ojo.dentro].y);
    if (ancho === 0) return 0;
    return Math.hypot(p[ojo.arriba].x - p[ojo.abajo].x,
      p[ojo.arriba].y - p[ojo.abajo].y) / ancho;
  }

  // Posición del iris en el sistema del propio ojo: u a lo largo de la línea
  // entre las comisuras (0 = fuera, 1 = dentro) y v perpendicular a ella,
  // ambas en anchos de ojo. No cambia al acercarse o girar la cara.
  function iris(p, ojo) {
    const o = p[ojo.fuera];
    const ex = p[ojo.dentro].x - o.x;
    const ey = p[ojo.dentro].y - o.y;
    const w2 = ex * ex + ey * ey;
    if (w2 === 0) return [0, 0];
    const cx = p[ojo.iris].x - o.x;
    const cy = p[ojo.iris].y - o.y;
    return [(cx * ex + cy * ey) / w2, (ex * cy - ey * cx) / w2];
  }

  // Pasa los puntos normalizados a píxeles del vídeo (x e y tienen escalas
  // distintas si no).
  function enPixeles(puntos, w, h) {
    return puntos.map((q) => ({ x: q.x * w, y: q.y * h }));
  }

  function caracteristicas(p, matriz) {
    const [uD, vD] = iris(p, OJO_DER);
    const [uI, vI] = iris(p, OJO_IZQ);
    // Matriz 4x4 por columnas: dirección de la cara (tercera columna),
    // giro lateral (primera columna) y posición de la cabeza.
    const m = matriz ? matriz.data : null;
    const pose = m
      ? [m[8], m[9], m[1], m[12] / 10, m[13] / 10, m[14] / 10]
      : [0, 0, 0, 0, 0, 0];
    return [uD, vD, uI, vI, ...pose];
  }

  // Grado 2: términos lineales, cuadrados y productos cruzados.
  function polinomio(z) {
    const t = [1, ...z];
    for (let i = 0; i < z.length; i++) {
      for (let j = i; j < z.length; j++) t.push(z[i] * z[j]);
    }
    return t;
  }

  // -------------------------------------------------------------- Regresión

  function resolver(A, b) {
    // Eliminación gaussiana con pivote parcial (A es pequeña: ~66×66).
    const n = b.length;
    const M = A.map((fila, i) => [...fila, b[i]]);
    for (let c = 0; c < n; c++) {
      let piv = c;
      for (let r = c + 1; r < n; r++) {
        if (Math.abs(M[r][c]) > Math.abs(M[piv][c])) piv = r;
      }
      [M[c], M[piv]] = [M[piv], M[c]];
      const d = M[c][c];
      if (Math.abs(d) < 1e-12) continue;
      for (let r = c + 1; r < n; r++) {
        const k = M[r][c] / d;
        if (k === 0) continue;
        for (let j = c; j <= n; j++) M[r][j] -= k * M[c][j];
      }
    }
    const x = new Array(n).fill(0);
    for (let r = n - 1; r >= 0; r--) {
      let s = M[r][n];
      for (let j = r + 1; j < n; j++) s -= M[r][j] * x[j];
      x[r] = Math.abs(M[r][r]) < 1e-12 ? 0 : s / M[r][r];
    }
    return x;
  }

  function entrenar() {
    if (muestras.length < MINIMO_MUESTRAS ||
      puntosCalibrados.size < MINIMO_PUNTOS) {
      modelo = null;
      return;
    }
    const d = muestras[0].f.length;
    const media = new Array(d).fill(0);
    const desv = new Array(d).fill(0);
    for (const s of muestras) s.f.forEach((v, i) => { media[i] += v; });
    media.forEach((_, i) => { media[i] /= muestras.length; });
    for (const s of muestras) {
      s.f.forEach((v, i) => { desv[i] += (v - media[i]) ** 2; });
    }
    desv.forEach((v, i) => {
      desv[i] = Math.max(Math.sqrt(v / muestras.length), 1e-6);
    });
    const X = muestras.map((s) =>
      polinomio(s.f.map((v, i) => (v - media[i]) / desv[i])));
    const k = X[0].length;
    const A = Array.from({ length: k }, () => new Array(k).fill(0));
    const bx = new Array(k).fill(0);
    const by = new Array(k).fill(0);
    X.forEach((fila, n) => {
      for (let i = 0; i < k; i++) {
        bx[i] += fila[i] * muestras[n].x;
        by[i] += fila[i] * muestras[n].y;
        for (let j = i; j < k; j++) A[i][j] += fila[i] * fila[j];
      }
    });
    const lambda = LAMBDA * muestras.length;
    for (let i = 0; i < k; i++) {
      for (let j = 0; j < i; j++) A[i][j] = A[j][i];
      if (i > 0) A[i][i] += lambda; // el término independiente no se penaliza
    }
    modelo = { media, desv, wx: resolver(A, bx), wy: resolver(A, by) };
    filtroX = filtroUnEuro();
    filtroY = filtroUnEuro();
  }

  function predecir(f) {
    const z = polinomio(f.map((v, i) => (v - modelo.media[i]) / modelo.desv[i]));
    let x = 0;
    let y = 0;
    for (let i = 0; i < z.length; i++) {
      x += z[i] * modelo.wx[i];
      y += z[i] * modelo.wy[i];
    }
    return [x, y];
  }

  // ------------------------------------------------------------------ Bucle

  function fotograma() {
    bucle = requestAnimationFrame(fotograma);
    if (!landmarker || !video || video.readyState < 2) return;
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
    const p = enPixeles(caras[0], video.videoWidth, video.videoHeight);
    ultimaCara = ahora;
    separacionOjos = Math.hypot(p[33].x - p[263].x, p[33].y - p[263].y);
    const ap = (apertura(p, OJO_DER) + apertura(p, OJO_IZQ)) / 2;
    const f = caracteristicas(p, r.facialTransformationMatrixes &&
      r.facialTransformationMatrixes[0]);
    if (ap >= APERTURA_MINIMA) {
      recientes.push({ t: ahora, f, usado: false });
      while (recientes.length && ahora - recientes[0].t > VENTANA_CLIC_MS) {
        recientes.shift();
      }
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
        outputFacialTransformationMatrixes: true,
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
    stop() {
      escuchador = null;
      sesion++;
      arrancando = null;
      apagar();
    },
    clearCalibration() {
      muestras = [];
      puntosCalibrados = new Set();
      modelo = null;
    },
    recordCalibration(x, y) {
      for (const r of recientes) {
        if (r.usado) continue;
        r.usado = true;
        muestras.push({ f: r.f, x, y });
      }
      puntosCalibrados.add(`${Math.round(x)},${Math.round(y)}`);
      entrenar();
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
