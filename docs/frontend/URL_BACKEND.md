# URL del backend en Flutter — TASK-076/080

Una sola fuente de la dirección del API: `AppConfig` (`Frontend/lib/core/config/app_config.dart`). Desde TASK-080, el valor por defecto de producción es la URL HTTPS pública ya creada en Railway:

```text
https://perfect-charisma-production.up.railway.app
```

**El usuario final no configura nada:** no hay campo, pantalla ni ajuste para escribir una IP, un servidor, una clave ni un token. La URL real viene compilada en la app.

## 1. Qué es `API_BASE_URL`

`API_BASE_URL` es un `--dart-define` de compilación que **sobrescribe** el valor por defecto, para pruebas locales o desarrollo. Su valor es **únicamente el host HTTPS**:

- ✅ `https://perfect-charisma-production.up.railway.app`
- ❌ `https://perfect-charisma-production.up.railway.app/api/v1`
- ❌ `https://perfect-charisma-production.up.railway.app/`
- ❌ `http://10.0.2.2:3000` o `http://localhost:3000` en un lanzamiento

No incluye `/api/v1` ni barra final: los servicios concatenan sus propias rutas (`/api/v1/health`, `/api/v1/agent/recommend`, `/api/v1/history`, `/api/v1/stats`). Si se incluye el prefijo en el define, la app pediría `/api/v1/api/v1/...`. Tampoco contiene tokens, contraseñas ni claves `service_role`.

### Comportamiento según el tipo de compilación

| Compilación | Sin `API_BASE_URL` | Con `API_BASE_URL` |
|---|---|---|
| Depuración (`flutter run`) | `http://10.0.2.2:3000` en emulador Android; `http://localhost:3000` en web/escritorio. Solo en depuración; nunca se muestra en pantalla. | Se usa el host indicado. |
| Perfil o lanzamiento (`flutter build ... --release`) | `https://perfect-charisma-production.up.railway.app` (valor por defecto fijado en `AppConfig.produccionApiBaseUrl`). | Se usa el host indicado. |

Todos los clientes HTTP toman la base de `AppConfig.resolvedApiBaseUrl` a través de `ApiConfigService.instance`; no hay otra URL quemada en `Frontend/lib/`. Los valores `10.0.2.2`/`localhost` solo se devuelven con la bandera de depuración `kDebugMode`.

## 2. Comandos exactos

Build de lanzamiento con la URL pública (el define explicita el mismo valor que ya es el valor por defecto):

```powershell
cd Frontend
flutter build apk --release --dart-define=API_BASE_URL=https://perfect-charisma-production.up.railway.app
```

El APK también apunta a Railway **sin** el define, porque el valor por defecto de producción ya está fijado en `AppConfig`. El define queda disponible como override para pruebas locales, por ejemplo en un emulador Android en depuración:

```powershell
cd Frontend
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

Esa dirección local es exclusivamente de depuración: no se usa en perfiles ni en el APK instalado. Usar la misma URL pública en las compilaciones de prueba contra el servicio desplegado y en la de lanzamiento.

## 3. Verificación con la URL pública

Comprobar el endpoint público del backend (definido en `Backend/src/app.js`; misma ruta que construye `ApiHealthService` en Flutter):

```powershell
curl.exe -i https://perfect-charisma-production.up.railway.app/api/v1/health
```

Respuesta esperada: `200` y cuerpo exacto `{"status":"ok","servicio":"StyleMate"}`. No incluye tokens, claves, versión interna ni datos de cuenta. La verificación integral del despliegue está a cargo de ORQ en `TASK-081`; este documento registra el comando, no afirma que ya fue ejecutado.

Si falla:

| Síntoma | Acción |
|---|---|
| Error de red / timeout | Confirmar que el servicio de Railway está activo, que el host y el esquema HTTPS son correctos y que el dispositivo tiene red. Revisar logs del proveedor. |
| `5xx` | Servicio no disponible: revisar despliegue, variables de entorno del backend y que `PORT`/`internal_port` coincidan con el healthcheck. |
| `401`/`403` | El health es público; revisar proxy o reglas que estén pidiendo sesión. En la app, una sesión vencida se resuelve iniciando sesión de nuevo. |
| `404` o cuerpo distinto | La base no es el servicio esperado, o se duplicó `/api/v1`. Corregir el define (solo host) y recompilar. |
| `200` pero la app no conecta | Repetir el build con la misma URL verificada; no escribir la dirección en la interfaz ni en un `.env`. |

La comprobación local, antes de desplegar, es `curl.exe -i http://localhost:3000/api/v1/health` con el backend en ejecución; esa dirección **no** se usa en el APK.

## 4. Aviso de privacidad y configuración

- La app instalada **no pide IP, servidor ni clave**; no se añadió campo, pantalla ni ajuste nuevo en TASK-076/080.
- Supabase Auth usa la configuración pública compilada y RLS protege los datos; ninguna clave privilegiada viaja en el cliente ni se escribe en el define.
- Las únicas direcciones `10.0.2.2`/`localhost` existen como constantes de depuración y no se devuelven en perfiles ni lanzamientos, aunque se active `SM_SHOW_SOURCE`.

Referencia del lado del servidor: `Backend/docs/DESPIEGUE_NUBE.md`, secciones 6 y 7 (solo lectura; este documento no cambia el backend ni publica el servicio).
