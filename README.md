# JobFlow AI

Plataforma gratuita para organizar la búsqueda de empleo, crear un currículum y practicar entrevistas. Aplicación estática compatible con GitHub Pages.

## Funciones

- Interfaz bilingüe (español/inglés) en todas las páginas, adaptable a móvil e instalable como PWA con accesos directos (vacantes, subir currículum, solicitudes, entrevistas).
- Seguimiento de solicitudes y creador de CV con almacenamiento local; con sesión iniciada se sincronizan con la cuenta.
- Vacantes recientes en la página principal al abrir (Remotive, caché 6 h), ordenadas por coincidencia con las habilidades de tu currículum, con filtros por categoría y guardado en un toque.
- Alertas de vacantes: guarda una búsqueda (con o sin sesión) y la página principal avisa cuando aparecen ofertas nuevas; notificación opcional del navegador. La revisión ocurre al abrir la app (sin servidor).
- Certificaciones gratuitas: sección con cursos sin costo en español e inglés (Capacítate para el empleo, Google Actívate, freeCodeCamp, HubSpot Academy y más).
- [`resume-import.html`](./resume-import.html): importa PDF, DOCX, TXT o una foto del currículum (OCR en el navegador, también para PDF escaneados); extrae datos, rellena un borrador editable, lo guarda en el dispositivo o en tu cuenta (bucket privado `documents` + respaldo en `cv_backups`) y lo exporta para CV Studio. Se llega desde el botón «Subir mi currículum» de la sección Currículum.
- [`account.html`](./account.html): autenticación Supabase, perfil sincronizado, búsqueda de vacantes reales (ofertas remotas de Remotive con caché local de 6 h y atribución, vacantes de la tabla `jobs` y enlaces directos a Indeed, LinkedIn, ZipRecruiter y Google Empleos; funciona sin sesión), búsquedas guardadas, solicitudes y respaldos de CV.
- [`cv-studio.html`](./cv-studio.html): editor avanzado con analizador de compatibilidad, generador de cartas de presentación, PDF y guardado/carga en la cuenta.
- [`interview.html`](./interview.html): preguntas de práctica en español e inglés, guía local basada en la estructura de respuesta e historial privado sincronizado.
- Esquema, RLS y Storage: [`supabase/schema.sql`](./supabase/schema.sql). Instrucciones: [`supabase/README.md`](./supabase/README.md).

## Importar un currículum

1. Abre la página principal y toca «Subir mi currículum» (o abre `resume-import.html` desde el sitio publicado).
2. Selecciona un PDF, DOCX, TXT o una foto JPG/PNG de tu currículum impreso (máximo 10 MB; desde el teléfono puedes usar la cámara o la galería). El procesamiento se realiza en el navegador; el archivo no se sube salvo que elijas guardarlo en tu cuenta.
3. Revisa y corrige los campos extraídos; la estructura del documento puede afectar el resultado.
4. Guarda el borrador local y abre CV Studio para cargarlo, descarga el respaldo JSON compatible o, con sesión iniciada, guarda el archivo original y el borrador en tu cuenta.

Las fotos y los PDF escaneados se leen con OCR en el navegador (Tesseract.js, español + inglés); la primera vez se descarga el lector. Los lectores de PDF/DOCX también se descargan desde CDN cuando se utilizan; TXT funciona sin esas bibliotecas.

## Activar sincronización

1. Crea un proyecto Supabase y ejecuta `supabase/schema.sql` en SQL Editor.
2. Ejecuta las migraciones en orden, incluida `supabase/migrations/002_cv_backup_unique.sql`.
3. En Supabase > Authentication > URL Configuration, agrega las URLs publicadas de `account.html` e `interview.html`.
4. Activa los proveedores que quieras usar en Authentication > Providers. Para cuentas con número de teléfono sin costo de SMS: activa **Phone** y apaga **Confirm phone** (el usuario entra con su número y contraseña). Si prefieres código por SMS/WhatsApp, deja **Confirm phone** encendido y configura un proveedor SMS (Twilio u otro, con costo por mensaje); la app ya incluye el campo para escribir el código.
5. Publica el sitio. Abre `account.html`, introduce la URL del proyecto y la clave **pública** `anon`/`publishable`, y crea una cuenta o inicia sesión.
6. No uses `service_role` en el navegador. La configuración de Supabase se guarda solo en el almacenamiento local de ese dispositivo.

GitHub Pages sirve los archivos estáticos; Supabase proporciona autenticación y datos. Las alertas automáticas por correo y la generación de IA en servidor requieren configurar una Edge Function y un proveedor externo; no están habilitadas por esta app. El entrenador de entrevistas funciona con criterios locales transparentes y no evalúa probabilidades de contratación.
