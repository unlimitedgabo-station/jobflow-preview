// Configuración PÚBLICA de Supabase para JobFlow AI.
// Solo van aquí la URL del proyecto y la clave pública (anon / publishable).
// NUNCA pongas service_role ni ninguna clave secreta en este archivo.
// En el repositorio se deja vacío: el despliegue reemplaza SOLO la línea
// "window.JOBFLOW_SUPABASE = { url: 'https://hrlqpjkbgnbjzponbaef.supabase.co', anonKey: 'sb_publishable_MCC0ilvTFb-FiIygsV7Dxg_HkvdTbTt' }; // PREVIEW jobflow-test
// (SUPABASE_URL y SUPABASE_ANON_KEY).
window.JOBFLOW_SUPABASE = { url: 'https://hrlqpjkbgnbjzponbaef.supabase.co', anonKey: 'sb_publishable_MCC0ilvTFb-FiIygsV7Dxg_HkvdTbTt' }; // PREVIEW jobflow-test

// Si hay configuración válida, la deja lista para account.html e interview.html.
// Si está vacía, no hace nada y se usa el formulario manual de account.html.
(function () {
  // Las claves JWT llevan su rol codificado: lo leemos para rechazar service_role.
  function jwtRole(k) {
    try { return JSON.parse(atob(k.split(".")[1].replace(/-/g, "+").replace(/_/g, "/"))).role; }
    catch (e) { return ""; }
  }
  try {
    var c = window.JOBFLOW_SUPABASE || {};
    var url = String(c.url || "").trim().replace(/\/$/, "");
    var key = String(c.anonKey || "").trim();
    if (!url || !key) return;
    var u = new URL(url);
    if (u.protocol !== "https:" || !/\.supabase\.co$/.test(u.hostname)) return;
    if (/service_role/.test(key) || key.indexOf("sb_secret_") === 0 || jwtRole(key) === "service_role") return;
    localStorage.setItem("jobflow_supabase_config_v1", JSON.stringify({ url: url, key: key }));
  } catch (e) { /* configuración inválida o sin almacenamiento */ }
})();
