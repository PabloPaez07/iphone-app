# Avisos

App para iPhone que graba recordatorios con tu voz y los hace sonar el día y a la hora que elijas.

Funciona con iOS 17 o posterior. Con iOS 26 o posterior avisa con una alarma, que suena aunque el iPhone
esté en silencio. Con versiones anteriores usa una notificación, que respeta el modo silencio.

## Instalarla con un Mac

Necesitas Xcode (gratis en la App Store del Mac), un cable y tu cuenta de Apple normal.

1. Abre `Avisos.xcodeproj`.
2. En Xcode, ve a **Settings > Accounts** y añade tu cuenta de Apple.
3. Toca **Avisos** en la columna izquierda, entra en **Signing & Capabilities** y en **Team** elige tu nombre
   (pone «Personal Team»).
4. Conecta el iPhone con el cable y acepta confiar en el Mac.
5. En el iPhone, activa **Ajustes > Privacidad y seguridad > Modo de desarrollador**. Se reinicia.
6. En Xcode, elige tu iPhone arriba y pulsa ▶.
7. Si el iPhone dice que el desarrollador no es de confianza, ve a **Ajustes > General > VPN y gestión de
   dispositivos**, toca tu cuenta y confía en ella.

Si en el paso 3 Xcode dice que el identificador no está disponible, cambia **Bundle Identifier** por otro
que te inventes, por ejemplo `es.tunombre.avisos`.

## Instalarla con Windows

Windows no puede compilar apps de iPhone, así que lo hace gratis un Mac de GitHub cada vez que cambia el código.

1. Descarga `Avisos.ipa` de la rama `descargas` de este repositorio.
2. Instala Sideloadly (sideloadly.io). Necesita iTunes y iCloud en sus versiones para web, no las de la
   Microsoft Store: los enlaces están en la misma página.
3. Conecta el iPhone con el cable y acepta confiar en el ordenador.
4. Arrastra `Avisos.ipa` a Sideloadly, escribe tu cuenta de Apple y pulsa **Start**.
5. En el iPhone, ve a **Ajustes > General > VPN y gestión de dispositivos**, toca tu cuenta y confía en ella.
6. Activa **Ajustes > Privacidad y seguridad > Modo de desarrollador**. Se reinicia.

Sideloadly no es de Apple y te pide una cuenta de Apple para firmar la app. Puedes crear una aparte y usarla
solo para esto.

## Renovarla cada 7 días

Con una cuenta gratuita, Apple hace caducar la app a los 7 días. Para renovarla, repite el último paso de la
instalación **sin borrar la app del iPhone**: así se conservan tus avisos. Después ábrela una vez.

La app te avisa el día antes. La fecha exacta está en sus ajustes.

## Primera prueba

Graba un aviso, entra en los ajustes de la app (la rueda de arriba) y pulsa **Probar dentro de 10 segundos**.
Bloquea el iPhone y espera. Si oyes un tono en vez de tu voz, cambia **Cómo te avisa** a **Notificación**.
