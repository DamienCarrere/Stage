# Documentation Technique — Pulsign App

**Version** : refacto-image-video
**Plateformes** : Android TV (iiyama) + Raspberry Pi 4 AOSP
**Stack** : Flutter 3.10.4+ / Dart 3.10+ / MVVM + Repository + Provider

---

## Table des matières

1. [Architecture globale](#1-architecture-globale)
2. [Point d'entrée — main.dart](#2-point-dentrée--maindart)
3. [Configuration](#3-configuration)
4. [ViewModels](#4-viewmodels)
5. [Services](#5-services)
6. [Repositories](#6-repositories)
7. [Models](#7-models)
8. [Views & Widgets](#8-views--widgets)
9. [Code natif Android](#9-code-natif-android)
10. [Flux globaux](#10-flux-globaux)
11. [Patterns notables](#11-patterns-notables)
12. [Assets & Dépendances](#12-assets--dépendances)

---

## 1. Architecture globale

```
┌─────────────────────────────────────────────────────────────────┐
│  main.dart  (Initialisation + Providers)                        │
└────────────────────────┬────────────────────────────────────────┘
                         │
              ┌──────────▼──────────┐
              │      AppView        │
              └──────┬──────────┬───┘
                     │          │
          ┌──────────▼──┐  ┌────▼──────────────────────────┐
          │EnrollmentView│  │DeviceView                     │
          └──────┬───────┘  │  ├─ PlaylistViewModel         │
                 │          │  └─ WallPlaylistViewmodel      │
                 │          └────────────────────────────────┘
                 │
        ┌────────▼────────────────────────────────────────┐
        │  Services (Singletons)                          │
        │  AblyService · EventService · MediaSyncService  │
        │  WallSyncService · NtpService · HeartbeatService│
        │  AppUpdateService · VideoProcessingService      │
        └────────┬────────────────────────────────────────┘
                 │
        ┌────────▼────────────────┐
        │  Repositories           │
        │  EnrollmentRepository   │
        │  DeviceRepository       │
        └────────┬────────────────┘
                 │
        ┌────────▼────────────────────────────────┐
        │  Backend + Storage                      │
        │  HTTP/Dio · Ably WebSocket · FileCache  │
        └─────────────────────────────────────────┘
```

**Pattern :** MVVM + Repository
**State management :** Provider 6 (`ChangeNotifierProvider` / `Consumer`)
**Cibles :** Android TV (iiyama 4K) + Raspberry Pi 4 AOSP

---

## 2. Point d'entrée — main.dart

`lib/main.dart`

Initialise dans l'ordre :
1. `MediaKit.ensureInitialized()` — décodeur vidéo
2. `dotenv.load()` — charge `.env`
3. `PaintingBinding` cache images : 500 images max, 1 GB
4. `initializeTimeZones()` (package timezone)
5. `EventService.instance.initFile()` — prépare debug.log
6. `SystemChrome.setEnabledSystemUIMode(immersiveSticky)` — kiosk

Arborescence **Provider** :
```
MultiProvider
├─ ChangeNotifierProvider: EnrollmentRepository
├─ ChangeNotifierProvider: DeviceRepository
├─ ChangeNotifierProxyProvider: EnrollmentViewModel (← EnrollmentRepository)
├─ ChangeNotifierProxyProvider: DeviceViewModel    (← DeviceRepository)
└─ ChangeNotifierProvider: SplashViewModel
```

---

## 3. Configuration

### `lib/config/api_config.dart`

| Propriété | Valeur |
|-----------|--------|
| `baseUrl` | `${ENV}_BASE_URL` depuis `.env` |
| `connectTimeout` | 5 secondes |
| `receiveTimeout` | 3 secondes |

Environnements :
- **DEV** : `https://dev.pulsign.fr`
- **PROD** : `https://pulsign.app`

### `.env`

```env
ENV=DEV
DEV_BASE_URL=https://dev.pulsign.fr
DEV_ABLY_API_KEY=...
PROD_BASE_URL=https://pulsign.app
PROD_ABLY_API_KEY=...
ADMIN_CODE=Pulsign2024!
```

### `lib/theme/theme.dart`

- `AppTheme` : couleurs statiques (`bgDark`, `bgCard`, `accent`, `accentLight`)
- `hexToColor(String hex)` : convertit hex → Color (fallback noir)

---

## 4. ViewModels

### 4.1 SplashViewModel

`lib/viewmodel/splash_viewmodel.dart`

- Récupère version via `PackageInfo.fromPlatform()`
- Détecte env DEV/PROD depuis `.env`
- Timer 7 secondes → `shouldNavigate = true`

**Propriétés :** `version`, `isDev`, `shouldNavigate`

---

### 4.2 EnrollmentViewModel

`lib/viewmodel/enrollment_activation/enrollment_viewmodel.dart`

**States :**
```dart
enum EnrollmentState { initializing, loading, noInternet, success, error }
```

**Flux enrollment :**
1. Vérification réseau (google.com, deadline 10s)
2. Pas réseau → `noInternet`, retry toutes les 5s
3. Réseau OK → `checkSavedToken()` (via DeviceViewModel), sinon `startEnrollment()`
4. `startEnrollment()` :
   - Collecte device info (model, OS, résolution)
   - `POST /api/device/enroll` → reçoit `activationCode`
   - Subscribe Ably `general:{activationCode}` (event `device.activated`)
   - Polling fallback HTTP `/api/device/activation` toutes les 10s

**Particularité :** double souscription Ably + polling HTTP pour robustesse réseau instable.

---

### 4.3 DeviceViewModel

`lib/viewmodel/enrollment_activation/device_viewmodel.dart`

**States :**
```dart
enum DeviceState { initial, loading, ready, error, unauthorized }
```

**Propriétés principales :**
| Propriété | Rôle |
|-----------|------|
| `accessToken` | Bearer token API |
| `deviceUuid` | Identifiant device |
| `locale`, `country` | Localisation |
| `manifest` | DeviceManifest courant |
| `syncCurrent`, `syncTotal` | Progression sync médias |
| `appUpdateMessage` | Message update en cours |
| `pendingAppUpdate` | Update en attente confirmation |

**Flux d'activation :**
1. `onDeviceActivated(Map data)` → parse et sauvegarde credentials
2. `EventService.init(token)` → active télémétrie
3. Subscribe device channel Ably (`manifest.updated`, `device.channel_changed`)
4. `HeartbeatService.start()` → keepalive 1 min
5. `AppUpdateService.start()` → vérification updates
6. `fetchManifest()` → `MediaSyncService.sync()` → `DeviceView`

**Gestion robustesse :**
- Max 12 retries × 5s au boot si manifest pas disponible
- Si 401 → clear credentials, retour enrollment
- Si offline → fallback manifest caché

**App updates :**
- `onConfirmInstall` : callback `Future<bool>` pour confirmation utilisateur
- `resolveInstallConsent(bool)` : résout la promesse

---

### 4.4 PlaylistViewModel

`lib/viewmodel/show_media/playlist_viewmodel.dart`

Gère playlist en mode screen normal — précharge, lit et bascule les items.

**Classe associée :**
```dart
class VideoPlayerBundle {
  final Player player;
  final VideoController controller;
}
```

**Propriétés media par index :**
- `videoControllers[i]` : VideoPlayerBundle
- `imagePaths[i]`, `imageProviders[i]` : Image
- `textModels[i]`, `clockModels[i]`, `countdownModels[i]`, etc.

**Flux preload (`preloadAll`) :**
1. Itère tous les items activés et triés
2. `preprocessVideoFile()` : hook virtuel (override en wall mode)
3. `preloadItem()` dispatch selon type :
   - `_preloadImage()` : précache via Flutter imageCache
   - `_preloadVideo()` : crée VideoPlayerBundle, hwdec=mediacodec-copy
   - `_preloadQrCode()`, `_preloadMenu()`, etc.

**Lecture :**
- `playCurrentItem()` : lance le player courant
- `nextItem()` : stop courant, lance suivant, reset timer
- Timer durée item → déclenche `nextItem()`

**Gate dispose :**
`_disposeGate` : Future qui garantit que les anciens Player sont libérés avant de créer les nouveaux (évite crash `DEAD_OBJECT` H264).

**Config décodeur vidéo :**
```dart
hwdec: 'mediacodec-copy'
hwdec-codecs: 'h264,hevc,vp9,av1'
// Pas d'audio, sync sur refresh rate écran
```

---

### 4.5 WallPlaylistViewmodel

`lib/viewmodel/show_media/wall_playlist_viewmodel.dart`

Étend `PlaylistViewModel` pour synchronisation multi-écrans.

**States :**
```dart
enum WallPlaylistState { preloading, waitingSync, playing, error }
```

**Spécificités :**
- Playlist construite à partir des **scènes** (pas directement `playlist.items`)
- Chaque scène a un `sceneMode` : `FULL_WALL` ou `PER_DEVICE`
- `_itemStartMs[]` : position de début de chaque item en ms (accumulé)
- Resync NTP toutes les 5 minutes

**Propriétés :**
| Propriété | Rôle |
|-----------|------|
| `wall` | WallModel (rows, cols, devices) |
| `screenPosition` | Position de cet écran (col, row) |
| `wallState` | État courant |
| `isReady` | true quand sync OK + seek effectué |
| `currentVideoBypassesWrapper` | true si item bypass WallViewportWrapper |

**`currentVideoBypassesWrapper` :**
```dart
// Pas de crop si wall 1×1
// PER_DEVICE → bypass toujours (any type)
// FULL_WALL + vidéo croppée → bypass
// FULL_WALL + non-vidéo → WallViewportWrapper
```

**Flux wall (`preloadAll`) :**
1. Si `wall.devices.length <= 1` → play direct sans sync
2. Sinon :
   - `WallSyncService.init(wall, totalDurationMs)`
   - `wallState = waitingSync`
   - `WallSyncService.reportReady()`
3. `_onPlaybackStart(startAt)` :
   - `_seekToNtpPosition()` → `calculateCurrentPositionMs()` → seek
   - `isReady = true`

**`nextItem()` override :**
```dart
@override
void nextItem() {
  if (!_syncActive) { super.nextItem(); return; }
  _seekToNtpPosition();
  _ntpService.syncIfStale().then((_) => _seekToNtpPosition());
}
```

**Crop vidéo wall (`preprocessVideoFile`) :**
```dart
// Si FULL_WALL :
//   1. VideoProcessingService.getVideoInfo() → dimensions source
//   2. Calcule cropX/Y/W/H selon col/row
//   3. VideoProcessingService.cropVideo() → fichier cropv2
//   4. Cache : {stem}_cropv2_{col}_{row}_{W}x{H}.mp4
```

---

## 5. Services

### 5.1 AblyService

`lib/service/ably_service.dart`
Singleton : `AblyService.instance`
Client Ably — gère pub/sub real-time sur tous les canaux.

**Canaux :**

| Canal | Events |
|-------|--------|
| `general:{activationCode}` | `device.enrolled`, `device.activated` |
| `device:{deviceUuid}` | `manifest.updated`, `device.channel_changed` |
| `company:{companyUuid}` | (réservé) |
| `wall:{wallId}` | `wall.sync.start` |
| `global:updates` | `app.update.available` |

**Reconnexion :**
Écoute les transitions de `ConnectionState`. Sur reconnexion après déconnexion → déclenche tous les callbacks enregistrés via `addOnReconnected(callback)`.

---

### 5.2 EventService

`lib/service/event_service.dart`
Singleton : `EventService.instance` + alias global `events`

**Log local :**
- Fichier : `documents/debug.log`
- Tronqué si > 1 MB
- Format : `[ISO8601] message`

**Queue télémétrie :**
- Max 500 entrées
- Flush toutes les 30s (ou immédiat si queue pleine)
- `POST /api/device/events` avec Bearer token

**Méthodes :**
| Méthode | Effet |
|---------|-------|
| `initFile()` | Crée debug.log |
| `init(token)` | Active envoi API |
| `log(msg)` | Fichier local uniquement |
| `error(msg)` | Fichier local + enqueue API |
| `event(type, msg, itemId?)` | Event sémantique (enqueued) |

---

### 5.3 HeartbeatService

`lib/service/heartbeat_service.dart`
Singleton : `HeartbeatService.instance`

- `start(repository)` : `Timer.periodic(1 min)` → `GET /api/device/heartbeat`
- Si 401 → `onUnauthorized()` → reset credentials + redémarrage

---

### 5.4 MediaSyncService

`lib/service/media_sync_service.dart`

**Arborescence stockage :**
```
documents/
├─ medias/
│   ├─ image/
│   ├─ video/
│   ├─ qrcode/
│   └─ menu/
├─ manifest.json
└─ debug.log
```

**Fichiers crop wall :** `{stem}_cropv2_{col}_{row}_{W}x{H}.mp4` (protégés de la purge)

**`sync(manifest)` :**
1. `MediaSizeService.fetchSizes()` : HEAD requests → Content-Length
2. Sync en parallèle : image, video, qrcode, menu
3. Progress : bytes si Content-Length dispo, sinon par fichiers
4. Purge orphelins post-sync
5. Précharge Google Fonts (FontPreloadService)

---

### 5.5 AppUpdateService

`lib/service/app_update_service.dart`
MethodChannel : `com.pulsign/device_features`

**Flux update :**
1. Check au démarrage + subscribe Ably `app.update.available`
2. Compare version sémantique
3. **Device owner** → download + install silent (PackageInstaller)
4. **Non-owner** → download silencieux → callback `onConfirmInstall()` → install

---

### 5.6 WallSyncService

`lib/service/wall_sync_service.dart`
Singleton : `WallSyncService.instance`

**States :**
```dart
enum WallSyncState { idle, preloading, waitingSync, playing, error }
```

**Flux :**
1. `init(wall, totalDurationMs)` : reset état, sync NTP, subscribe `wall:{wallId}`
2. `reportReady()` → `POST /api/device/wall-sync/ready`
3. Backend retourne `status`, `readyCount`, `expectedCount`, `startAt`
4. Cas `isStarting/isPlaying` → `_startPlayback(startAt)`
5. Cas `isWaiting` + allDevicesReady → démarrage forcé (contournement bug backend)
6. Cas `isWaiting` → `_startRetryTimer()` (15s)
7. Ably `wall.sync.start` → `_onWallStartReceived()` → `_startPlayback()`

**Garde génération (`_generation`) :**
Si `reset()` est appelé pendant un `Future.delayed` (délai avant startAt), la génération change et le Future de l'ancien cycle est ignoré.

**Timeouts :**
| Mécanisme | Délai |
|-----------|-------|
| Retry reportReady | 15s |
| Timeout global waitingSync | 90s → démarrage forcé |
| Error recovery | 60s |

**Callbacks :**
- `onStateChanged(WallSyncState)` : ui update loading/sync/playing
- `onPlaybackStart(DateTime startAt)` : déclenche seek + isReady=true

**`calculateCurrentPositionMs()` :**
```dart
elapsed = nowUtc - startAt
position = elapsed % totalDurationMs
// NTP si sync, sinon compensation serverOffsetMs
```

---

### 5.7 NtpService

`lib/service/ntp_service.dart`
Singleton : `NtpService.instance`

- `sync()` : `NTP.getNtpOffset()` depuis `pool.ntp.org` (timeout 5s)
- `syncIfStale(minInterval)` : resync seulement si cache > 1 min
- `nowUtc`, `nowLocal`, `now`, `nowMs` : temps corrigé offset NTP

---

### 5.8 VideoProcessingService

`lib/service/video_processing_service.dart`
MethodChannel : `com.pulsign/video_processing`

| Méthode | Description |
|---------|-------------|
| `getVideoInfo(path)` | → `VideoInfo(width, height, durationUs)` |
| `cropVideo(input, output, cropX, cropY, cropW, cropH, outW?, outH?)` | → `bool` |

Délègue au plugin Kotlin `VideoProcessingPlugin` via MethodChannel.

---

### 5.9 FfmpegService *(déprécié)*

`lib/service/ffmpeg_service.dart`

Localise ou extrait ffmpeg/ffprobe depuis les assets APK. Remplacé par `VideoProcessingService` (MediaCodec GPU).

---

### 5.10 MediaSizeService

`lib/service/media_size_service.dart`

- `fetchSizes(List<url>)` → `Map<url, bytes>` via HEAD requests parallèles
- Utilisé par MediaSyncService pour progression en bytes

---

### 5.11 FontPreloadService

`lib/service/font_preload_service.dart`

- Extrait noms de fonts depuis tous les items du manifest
- Précharge en tous fontWeight (normal, w500, bold) via `GoogleFonts.pendingFonts()`

---

## 6. Repositories

### 6.1 EnrollmentRepository

`lib/repository/enrollment_repository.dart`

| Méthode | Endpoint |
|---------|----------|
| `enrollDevice(info)` | `POST /api/device/enroll` |
| `checkActivationStatus(code)` | `POST /api/device/activation` |
| `getDeviceInfo()` | device_info_plus (model, OS, résolution) |

---

### 6.2 DeviceRepository

`lib/repository/device_repository.dart`

**Persistance locale :**
- `device_config.json` : access_token, device_uuid, locale, country
- `manifest.json` : manifest caché (offline fallback)

**Endpoints :**
| Méthode | Endpoint |
|---------|----------|
| `fetchManifest()` | `GET /api/device/manifest` (Bearer) |
| `sendHeartbeat()` | `GET /api/device/heartbeat` |
| `wallSyncReady(wallId)` | `POST /api/device/wall-sync/ready` |
| `checkAppUpdate()` | `GET /api/device/app-update/latest` |
| `sendEvents(events)` | `POST /api/device/events` |

---

## 7. Models

### 7.1 DeviceManifest

`lib/model/show_media/manifest/device_manifest_model.dart`

| Propriété | Rôle |
|-----------|------|
| `mode` | `screen` / `wall` / `none` |
| `playlist` | Playlist (mode screen) |
| `scenes` | List<SceneModel> (mode wall) |
| `wall` | WallModel |
| `screenPosition` | ScreenPositionModel (col, row) |
| `orientation` | `landscape` / `portrait` |
| `version` | Hash version courante |

**Getters :** `isPortrait`, `isScreenMode`, `isWallMode`, `hasPlaylist`, `allPlaylistItems`

---

### 7.2 PlaylistItem

`lib/model/show_media/manifest/playlist_item_model.dart`

| Propriété | Rôle |
|-----------|------|
| `id` | Identifiant |
| `type` | `text`, `clock`, `countdown`, `qrcode`, `image`, `video`, `text_image`, `menu`, `weather`, `vehicle_ads`, `real_estate` |
| `position` | Ordre d'affichage |
| `duration` | Durée en secondes |
| `enabled` | Actif/inactif |
| `config` | Map<String, dynamic> config spécifique au type |

---

### 7.3 WallModel / WallDeviceModel

`lib/model/show_media/manifest/wall_model.dart`

- `WallModel` : `id`, `name`, `rows`, `columns`, `devices`, `totalScreens`
- `WallDeviceModel` : `id`, `uuid`, `col`, `row`, `name`

---

### 7.4 SceneModel

`lib/model/show_media/manifest/scene_model.dart`

- `sceneMode` : `FULL_WALL` (vidéo croppée sur tout le wall) ou `PER_DEVICE` (contenu propre à chaque écran)
- `playlist` : items de la scène

---

### 7.5 WallSyncResponseModel

`lib/model/show_media/manifest/wall_sync_response_model.dart`

| Getters | Condition |
|---------|-----------|
| `isWaiting` | status == 'waiting' |
| `isStarting` | status == 'starting' ou 'started' |
| `isPlaying` | status == 'playing' |
| `isTimeout` | status == 'timeout' |
| `allDevicesReady` | readyCount >= expectedCount |

---

### 7.6 Modèles config

`lib/model/show_media/config/`

| Fichier | Modèle |
|---------|--------|
| `text_model.dart` | `TextModel` (text, fontSize, fontFamily, color, alignment) |
| `clock_model.dart` | `ClockModel` (format, timezone, fontSize, fontFamily) |
| `countdown_model.dart` | `CountdownModel` (targetDate, fontSize, fontFamily) |
| `qr_code_model.dart` | `QrCodeModel` (data, text, hasMedia, isVideo, mediaPosition) |
| `text_image_model.dart` | `TextImageModel` (text, mediaUrl, isVideo) |
| `menu_model.dart` | `MenuModel` (items[], bgMedia, titleImage) |
| `weather_model.dart` | `WeatherModel` (temp, forecast[], iconUrl) |
| `vehicle_ads_model.dart` | `VehicleAdsModel` (imageUrl, text) |
| `real_estate_model.dart` | `RealEstateModel` (imageUrl, price, address, description) |

---

## 8. Views & Widgets

### 8.1 Views principales

| Fichier | Rôle |
|---------|------|
| `view/splash_view.dart` | Splash 7s (logo + version) |
| `view/app_view.dart` | Root : EnrollmentView ou DeviceView |
| `view/enrollment_activation/enrollment_view.dart` | Enrollment (QR code, loader, erreur) |
| `view/device/device_view.dart` | Gère lifecycle PlaylistVM / WallPlaylistVM |
| `view/show_media/show_media_view.dart` | Affichage mode screen |
| `view/show_media/wall_media_view.dart` | Affichage mode wall |

#### DeviceView — logique clé

- `_updatePlaylistVM()` : déclenché sur chaque changement de manifest
  - Dispose ancien viewmodel → crée nouveau selon mode
  - `_currentVersion` : évite recréation si version inchangée
- `_maybeRotateForPortrait()` : si OS n'a pas tourné l'écran (TV non-AOSP) → RotatedBox
- `_maybeShowUpdateConsentDialog()` : popup confirmation MAJ

#### WallMediaView — logique clé

- `didChangeDependencies` + `addPostFrameCallback` → `preloadAll()` (une seule fois par instance)
- Gate `isReady` : tant que false → écran chargement
- Gate `wallState` : messages différents selon état (`preloading`, `waitingSync`, `error`)
- `currentVideoBypassesWrapper` → contourne `WallViewportWrapper` pour PER_DEVICE ou vidéos croppées

---

### 8.2 Modules affichage

`lib/widgets/show_media/modules/`

| Module | Rôle |
|--------|------|
| `text_module.dart` | Texte stylisé (Google Fonts, couleur, alignement) |
| `clock_module.dart` | Horloge temps réel (timezone, format) |
| `countdown_module.dart` | Compte à rebours vers targetDate |
| `qr_code_module.dart` | QR code + texte + fond blanc optionnel + média |
| `image_module.dart` | Image depuis fichier local |
| `video_module.dart` | Vidéo via media_kit VideoPlayer |
| `text_image_module.dart` | Split layout texte + image/vidéo |
| `menu_module.dart` | Menu interactif (bg, titre, items avec icônes) |
| `weather_module.dart` | Météo (temp, prévisions, icône) |
| `vehicle_ads_module.dart` | Annonce véhicule (image + texte) |
| `real_estate_module.dart` | Annonce immobilière (image + prix + description multiline) |

---

### 8.3 Widgets partagés

| Fichier | Rôle |
|---------|------|
| `widgets/show_media/wall/wall_viewport_wrapper.dart` | Clip/scale la région viewport du wall |
| `widgets/show_media/shared/media_split_layout.dart` | Layout texte + média côte à côte |
| `widgets/show_media/shared/media_side_widget.dart` | Widget affichage côté média |
| `widgets/notification_banner.dart` | Bandeau notification (playlist modifiée, MAJ) |
| `widgets/debug_token_button.dart` | Bouton debug affichant les credentials |
| `widgets/enrollment_activation/device/device_activated_screen.dart` | Écran activation |

---

## 9. Code natif Android

### 9.1 MainActivity.kt

`android/app/src/main/kotlin/com/example/pulsign_app/MainActivity.kt`

MethodChannel `com.pulsign/device_features` :

| Méthode | Effet |
|---------|-------|
| `startKioskMode` | Lock écran, désactive home/recents |
| `isDeviceOwner` | Retourne bool |
| `setOrientation` | Landscape / portrait via Display Settings |
| `installApk` | PackageInstaller (device owner) ou Intent |
| `getResolution` | Résolution écran (pixels réels) |

**Scaling 4K → 1080p :**
- `attachBaseContext()` : détecte écran > 1920px → ajuste densité DPI
- `force1080p()` : via IWindowManager ou root
- `force1080pViaViewScale()` : scale viewport si fallback nécessaire
- `force60fps()` : force mode 60 Hz
- `getRenderMode()` : TextureView (pas SurfaceView) pour scale correct

**Auto-start :**
- `AutoStartReceiver` : `BOOT_COMPLETED` → relance app

---

### 9.2 VideoProcessingPlugin.kt

`android/app/src/main/kotlin/com/example/pulsign_app/VideoProcessingPlugin.kt`

Pipeline GPU de crop vidéo :
```
MediaExtractor → MediaCodec H264 decoder
              → Surface → SurfaceTexture
              → OpenGL ES 2.0 (GLSL crop/resize shader)
              → EGL surface (EGL_RECORDABLE_ANDROID)
              → MediaCodec H264 encoder
              → MediaMuxer → fichier .mp4
```

**Fix PTS :** `ptsQueue` stocke les timestamps du décodeur et les injecte dans le muxer pour éviter l'accélération vidéo.

**Thread safety :** `mainHandler.post { result.success(true) }` — callbacks Flutter toujours sur main thread.

**Méthodes MethodChannel :**
- `getVideoInfo(path)` → `{width, height, durationUs}`
- `cropVideo(...)` → `true/false`

---

## 10. Flux globaux

### 10.1 Flux Enrollment

```
SplashView (7s)
    │
    ▼
AppView → EnrollmentViewModel
    │
    ├─ Vérif réseau (10s deadline, retry 5s)
    │
    ├─ checkSavedToken() → OK → DeviceView
    │
    └─ startEnrollment()
          │
          ├─ Collecte device info (model, OS, résolution)
          ├─ POST /api/device/enroll → activationCode
          ├─ Affiche QR code
          ├─ Subscribe Ably general:{activationCode}
          └─ Polling fallback /api/device/activation (10s)

Backend publie device.activated via Ably
    │
    ▼
DeviceViewModel.onDeviceActivated()
    ├─ Sauvegarde token/uuid dans device_config.json
    ├─ EventService.init(token)
    ├─ Subscribe device:{uuid} (manifest.updated)
    ├─ HeartbeatService.start()
    ├─ AppUpdateService.start()
    └─ fetchManifest() → MediaSyncService.sync() → DeviceView
```

---

### 10.2 Flux Media Display (mode screen)

```
DeviceViewModel.fetchManifest()
    │
    ▼
MediaSyncService.sync(manifest)
    ├─ HEAD requests → Content-Length (MediaSizeService)
    ├─ Download manquants en parallèle
    ├─ Purge orphelins
    └─ Précharge Google Fonts

DeviceView._updatePlaylistVM()
    └─ PlaylistViewModel(manifest)

WallMediaView.didChangeDependencies()
    └─ preloadAll(context)
          ├─ preloadItem() × N items
          │    ├─ _preloadImage() : précache flutter imageCache
          │    ├─ _preloadVideo() : VideoPlayerBundle (hwdec=mediacodec-copy)
          │    └─ etc.
          └─ playCurrentItem()
               └─ Timer durée → nextItem() → loop
```

---

### 10.3 Flux Wall Mode (multi-écrans)

```
DeviceManifest.mode = 'wall'
    │
    ▼
WallPlaylistViewmodel(manifest, wall, screenPosition)
    │
preloadAll()
    ├─ Précharge items des scènes
    │    └─ FULL_WALL vidéo : VideoProcessingService.cropVideo()
    │         → {stem}_cropv2_{col}_{row}_{W}x{H}.mp4
    │
    ├─ Si wall.devices <= 1 → play direct (pas de sync)
    │
    └─ WallSyncService.init(wall, totalDurationMs)
          └─ NTP.sync()
          └─ Subscribe wall:{wallId}

WallSyncService.reportReady()
    └─ POST /api/device/wall-sync/ready
          │
          ├─ isStarting/isPlaying → _startPlayback(startAt)
          ├─ isWaiting + allDevicesReady → _startPlayback(now)
          ├─ isWaiting → retry 15s
          └─ isTimeout → error → retry 60s
                              → timeout global 90s → _startPlayback(now)

Ably wall.sync.start → _onWallStartReceived() → _startPlayback(startAt)

_startPlayback(startAt)
    ├─ Si startAt dans futur → Future.delayed (gardé par _generation)
    └─ onPlaybackStart(startAt)
          └─ _seekToNtpPosition()
                ├─ elapsed = NTP.now - startAt
                ├─ position = elapsed % totalDurationMs
                └─ _seekToPosition(position)
                      └─ isReady = true → affichage contenu
```

---

### 10.4 Flux App Update

```
AppUpdateService.start()
    ├─ GET /api/device/app-update/latest
    └─ Subscribe Ably global:updates (app.update.available)

Si version > courante :
    ├─ _downloadApk(update) → fichier .apk temporaire
    │
    ├─ Device owner → install silent (PackageInstaller)
    │
    └─ Non-owner → callback onConfirmInstall()
                        └─ Popup dialog (DeviceView)
                             └─ resolveInstallConsent(bool)
                                  └─ _installApkFile(path)
```

---

## 11. Patterns notables

### Singleton Services
Tous les services partagés sont des singletons :
```dart
static final AblyService instance = AblyService._();
```

### Gate dispose (VideoPlayerBundle)
`_disposeGate` : Future synchronisant la libération des anciens Player avant création des nouveaux. Évite le crash `DEAD_OBJECT` H264 sur Android.

### Génération counter (WallSyncService)
`_generation` : incrémenté à chaque `init()`. Les `Future.delayed` capturent leur génération et sont annulés si `reset()` est appelé entre-temps.

### Double souscription (Enrollment)
Ably + HTTP polling en parallèle. Si Ably échoue (réseau instable), le polling prend le relais.

### Fallback offline
- Manifest : `manifest.json` local si API injoignable
- Médias : fichiers téléchargés précédemment

### Portrait sur TV non-AOSP
`RotatedBox(quarterTurns: 1)` si l'OS n'a pas physiquement tourné l'écran (`MediaQuery.size.width > height`).

### Retry sémantique
Chaque service a sa propre stratégie :
- EnrollmentViewModel : retry 5s si pas réseau
- DeviceViewModel : 12 × 5s pour manifest au boot
- WallSyncService : 15s retry, 90s timeout global, 60s error recovery
- HeartbeatService : 1 min, 401 → reset

---

## 12. Assets & Dépendances

### Assets
```
assets/
├─ images/
│   ├─ PULSIGN_LogoBlanc.svg
│   ├─ ActivationPULSIGN_Empty.jpg
│   └─ pulsign_icon_white.png
├─ fonts/
│   └─ Rubik-*.ttf (Regular, Medium, Bold, BoldItalic, BlackItalic)
└─ tools/
    ├─ arm64-v8a/ffmpeg, ffprobe   (déprécié)
    └─ armeabi-v7a/ffmpeg, ffprobe (déprécié)
```

### Dépendances principales (pubspec.yaml)

| Package | Version | Rôle |
|---------|---------|------|
| `provider` | 6.1.5 | State management |
| `dio` | 5.9.1 | HTTP client |
| `ably_flutter` | 1.2.43 | Real-time pub/sub |
| `media_kit` | 1.2.6 | Lecteur vidéo |
| `media_kit_video` | 2.0.1 | Widget vidéo |
| `ntp` | 2.0.0 | Sync horloge |
| `timezone` | 0.11.0 | Fuseaux horaires |
| `device_info_plus` | 12.3.0 | Infos device |
| `package_info_plus` | 9.0.0 | Version app |
| `path_provider` | 2.1.5 | Chemins stockage |
| `flutter_dotenv` | 6.0.0 | Variables d'env |
| `google_fonts` | - | Polices dynamiques |
| `flutter_svg` | - | SVG |
| `flutter_html` | - | Rendu HTML |
| `qr_flutter` | 4.1.0 | Génération QR code |
| `auto_size_text` | 3.0.0 | Texte auto-resize |
| `restart_app` | 1.3.2 | Redémarrage app |

### Stockage persistant

| Fichier | Contenu |
|---------|---------|
| `device_config.json` | access_token, device_uuid, locale, country |
| `manifest.json` | Cache manifest offline |
| `medias/{type}/{filename}` | Médias téléchargés |
| `debug.log` | Logs applicatifs |
