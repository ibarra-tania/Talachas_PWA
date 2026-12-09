/**
 * Foto de perfil en la PWA: elegir + recortar + comprimir en el navegador.
 *
 *   talachas.imagen.elegir(maxLado, calidad)
 *     → Promise<{ datos: Uint8Array, tipo: "image/webp" | "image/jpeg" } | { error } | null>
 *
 * Recorta al centro en cuadrado, reduce a `maxLado` px y codifica en WebP
 * (JPEG si el navegador no sabe codificar WebP). Una foto de 12 MP queda en
 * ~30–60 KB: muy por debajo del límite de 500 KB del bucket `avatares`.
 * `null` = la persona cerró el selector sin elegir.
 */
(function () {
  "use strict";

  function aBlob(canvas, tipo, calidad) {
    return new Promise(function (resolver) { canvas.toBlob(resolver, tipo, calidad); });
  }

  function comprimir(archivo, maxLado, calidad) {
    return createImageBitmap(archivo, { imageOrientation: "from-image" })
      .then(function (bmp) {
        var lado = Math.min(bmp.width, bmp.height);
        var destino = Math.min(maxLado, lado);
        var canvas = document.createElement("canvas");
        canvas.width = canvas.height = destino;
        var ctx = canvas.getContext("2d");
        ctx.imageSmoothingQuality = "high";
        ctx.drawImage(bmp, (bmp.width - lado) / 2, (bmp.height - lado) / 2, lado, lado, 0, 0, destino, destino);
        if (bmp.close) bmp.close();
        return aBlob(canvas, "image/webp", calidad).then(function (b) {
          // Safari < 16 devuelve PNG al pedir WebP: se usa JPEG.
          return b && b.type === "image/webp" ? b : aBlob(canvas, "image/jpeg", calidad);
        });
      })
      .then(function (blob) {
        return blob.arrayBuffer().then(function (buf) {
          return { datos: new Uint8Array(buf), tipo: blob.type };
        });
      });
  }

  function elegir(maxLado, calidad) {
    return new Promise(function (resolver) {
      var input = document.createElement("input");
      input.type = "file";
      input.accept = "image/jpeg,image/png,image/webp,image/heic,image/heif";
      input.style.display = "none";
      document.body.appendChild(input);

      var hecho = false;
      function fin(valor) {
        if (hecho) return;
        hecho = true;
        input.remove();
        resolver(valor);
      }

      input.addEventListener("cancel", function () { fin(null); });
      input.addEventListener("change", function () {
        var archivo = input.files && input.files[0];
        if (!archivo) return fin(null);
        comprimir(archivo, maxLado || 512, calidad || 0.85).then(fin, function () {
          fin({ error: "formato" }); // p. ej. HEIC en Chrome: no se puede decodificar
        });
      });
      input.click();
    });
  }

  window.talachas = window.talachas || {};
  window.talachas.imagen = { elegir: elegir };
})();
