# Publicar CicloPE

CicloPE es un proyecto personal. Todo lo de publicación va a tu nombre: tu Apple ID, tu Gmail, tu
clave y tu repositorio. No uses cuentas, equipos de Apple, certificados, claves ni gestores de
contraseñas del trabajo.

- Textos y respuestas de los formularios: [textos-tiendas.md](textos-tiendas.md).
- Política de privacidad y página de soporte: [`docs/`](../docs).

## Antes de empezar

- [ ] Cuenta de **Google Play Console** con tu Gmail personal (pago único).
- [ ] Cuenta de **Apple Developer** con tu Apple ID personal (pago anual).
- [ ] Un **correo de contacto** para la app. Mejor uno creado solo para CicloPE que tu correo
      personal: aparece público en las tiendas y en la política.
- [ ] Reemplazar `[TU NOMBRE]`, `[TU CORREO DE CONTACTO]` y `[FECHA DE PUBLICACIÓN]` en `docs/` y en
      `textos-tiendas.md`.
- [ ] Revisar que el nombre esté libre (Indecopi y App Store Connect).
- [ ] Google Play, cuentas personales nuevas: suele pedir una **prueba cerrada de 14 días con al
      menos 12 testers** antes de la producción. Ve juntándolos.

## Política de privacidad y soporte (GitHub Pages)

Las dos tiendas piden una URL pública de la política, y App Store una de soporte. `docs/` ya las tiene.

1. En GitHub, repo `IsaacAmp24/mi_vida_universitaria` → **Settings → Pages**.
2. **Source**: Deploy from a branch → rama `main`, carpeta `/docs` → Save.
3. En unos minutos quedan en:
   - `https://isaacamp24.github.io/mi_vida_universitaria/`
   - `https://isaacamp24.github.io/mi_vida_universitaria/privacidad.html`

GitHub Pages gratis necesita que el repo sea **público**. Si quieres el código privado, publica solo
la carpeta `docs/` en otro repo público tuyo, o en otro sitio tuyo.

## Android: clave de subida

Google Play firma la app que la gente descarga con su propia clave (Play App Signing, activado por
defecto). Tú firmas cada subida con tu **clave de subida**. Si un día la pierdes, se puede pedir a
Google que la cambie desde Play Console, pero conviene no llegar a eso.

### 1. Crear la clave (una sola vez)

Hazlo en una computadora tuya, no en la del trabajo. Necesita Java 17 o superior (`keytool`).

```bash
keytool -genkeypair -v -keystore ~/ciclope/ciclope-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Te pide dos contraseñas y tus datos (nombre y país bastan). Guarda el archivo `.jks` y las
contraseñas en tu propio gestor de contraseñas o en un respaldo personal. **Nunca** lo subas a git:
`android/.gitignore` ya ignora `*.jks` y `key.properties`.

### 2. Decirle a Gradle dónde está

Crea `android/key.properties` (no se sube a git):

```properties
storePassword=<la contraseña del almacén>
keyPassword=<la contraseña de la clave>
keyAlias=upload
storeFile=/ruta/completa/a/ciclope-upload.jks
```

Sin este archivo el release se firma con la clave de depuración: sirve para probar, pero Google Play
lo rechaza.

### 3. Compilar y comprobar

```bash
flutter build appbundle --release
```

```bash
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```

`Owner` tiene que mostrar tus datos, no `CN=Android Debug`. El archivo que se sube a Play Console es
`build/app/outputs/bundle/release/app-release.aab`.

Antes de cada subida nueva, sube la versión en `pubspec.yaml` (`1.0.0+1` → `1.0.1+2`): el número
después del `+` tiene que crecer siempre.

## iPhone: firma con tu equipo

El proyecto no trae ningún equipo de Apple fijado: lo eliges al firmar.

1. Abre `ios/Runner.xcworkspace` en Xcode.
2. **Xcode → Settings → Accounts**: agrega tu Apple ID personal.
3. En los targets **Runner** y **MiVidaWidget** → **Signing & Capabilities**: marca *Automatically
   manage signing* y elige **tu** equipo.

   Si el Mac también tiene una cuenta del trabajo, aparecerán los dos equipos: elige el tuyo.
4. Xcode registra a tu nombre el identificador `io.github.isaacamp24.ciclope`, el del widget y el
   App Group `group.io.github.isaacamp24.ciclope`.
5. **Product → Archive** y luego **Distribute App → App Store Connect**.

Al elegir tu equipo, Xcode lo anota en `ios/Runner.xcodeproj/project.pbxproj`. Ese cambio sí puede ir
en un commit porque es tuyo; solo revisa que nunca quede el de una cuenta del trabajo.

## Lo que falta después

- Capturas de pantalla para cada tienda.
- Ícono de 512×512 (Google Play) y gráfico destacado de 1024×500.
