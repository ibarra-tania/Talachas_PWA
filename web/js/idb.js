/**
 * Envoltorio mínimo con Promesas sobre IndexedDB, compartido por la página
 * (outbox.js) y el Service Worker (sw.js vía importScripts).
 *
 * Base `talachas-pwa` v1:
 *   - outbox: operaciones pendientes (autoIncrement) → Background Sync.
 *   - meta:   pares clave/valor (p. ej. el JWT vigente para el SW).
 */
(function (global) {
  "use strict";

  var NOMBRE = "talachas-pwa";
  var VERSION = 1;
  var _db = null;

  function abrir() {
    if (_db) return Promise.resolve(_db);
    return new Promise(function (resolve, reject) {
      var req = indexedDB.open(NOMBRE, VERSION);
      req.onupgradeneeded = function () {
        var db = req.result;
        if (!db.objectStoreNames.contains("outbox")) {
          db.createObjectStore("outbox", { keyPath: "id", autoIncrement: true });
        }
        if (!db.objectStoreNames.contains("meta")) db.createObjectStore("meta");
      };
      req.onsuccess = function () { _db = req.result; resolve(_db); };
      req.onerror = function () { reject(req.error); };
    });
  }

  function tx(store, modo, fn) {
    return abrir().then(function (db) {
      return new Promise(function (resolve, reject) {
        var t = db.transaction(store, modo);
        var resultado = fn(t.objectStore(store));
        t.oncomplete = function () { resolve(resultado && "result" in resultado ? resultado.result : resultado); };
        t.onerror = function () { reject(t.error); };
        t.onabort = function () { reject(t.error); };
      });
    });
  }

  global.talachasIdb = {
    agregar: function (store, valor) { return tx(store, "readwrite", function (s) { return s.add(valor); }); },
    poner: function (store, valor, clave) { return tx(store, "readwrite", function (s) { return s.put(valor, clave); }); },
    leer: function (store, clave) { return tx(store, "readonly", function (s) { return s.get(clave); }); },
    todos: function (store) { return tx(store, "readonly", function (s) { return s.getAll(); }); },
    borrar: function (store, clave) { return tx(store, "readwrite", function (s) { return s.delete(clave); }); },
  };
})(typeof self !== "undefined" ? self : window);
