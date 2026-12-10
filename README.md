# Horizon OS Tablet — Lenovo Tab M10 FHD Plus (TB-X606X)

Dalla versione 0.3.0 Horizon OS Tablet è **Linux**: [Ubuntu Touch](https://ubports.com) 24.04 (UBports)
con l'interfaccia Lomiri e lo stile di Horizon OS. Non è più Android: il codice della versione Android (fino alla 0.2.x)
resta nella storia di git, fino al commit `e00e1eb`.

Cosa c'è:

- **barra a pillola** viola in basso: Start (tutte le app, con la ricerca), app fissate, app aperte con il puntino;
  **orologio in alto**; colore d'accento #cc4df0 e sfondo Horizon;
- **Horizon Setup**: lingua (l'italiano è proposto), tastiera, Wi-Fi, fuso orario, utente, Horizon Account, codice;
- **App Store** come quello del PC: app consigliate e ricerca in **Flathub** (solo app per ARM 64 bit, quelle adatte
  al tocco prima) e **OpenStore** (le app di Ubuntu Touch);
- **Horizon Kinect** per Linux: il tablet come secondo schermo del PC con [Horizon OS](https://github.com/HorizonDEV-sbx/Horizon-OS);
- **Horizon Account** nel Setup e in **Impostazioni → Horizon** (sfondo sincronizzato);
- **Aggiornamenti** firmati da Horizon (Ed25519, la stessa chiave di Horizon OS per PC).

Il tablet ha un processore ARM (MediaTek Helio P22T): la ISO di Horizon OS per PC non funziona qui.

> **Attenzione — leggi prima.**
> - L'installazione **cancella tutti i dati** del tablet.
> - Horizon OS Tablet 0.3.x **non è ancora stato provato su un TB-X606X vero**: kernel, sistema e app si
>   costruiscono e sono controllati al computer (vedi «Cosa è stato provato»), ma il primo avvio sul tablet è una prova.
> - Fotocamere, GPS e modem LTE dipendono dai driver Lenovo e potrebbero non funzionare.
> - Per tornare ad Android di Lenovo vedi l'ultima sezione: si può sempre.

## Come funziona

Ubuntu Touch usa i driver Android del tablet tramite **Halium 9** (libhybris, Android in un contenitore LXC).
Il port di UBports per il TB-X606 usa il kernel Lenovo **Android 9** (Linux 4.9), quindi lo zip scrive:

| Partizione | Cosa ci va |
|---|---|
| `boot` | kernel Lenovo Android 9 (con le opzioni che servono a Ubuntu Touch) + initramfs Halium |
| `vendor`, `dtbo` | driver Lenovo **Android 9** (dal firmware Lenovo, vedi sotto) |
| `vbmeta` | verifica disattivata |
| `system` | il sistema Horizon (Ubuntu Touch 24.04, `ubuntu.img`): la partizione Android non serve più |
| `userdata` | formattata in ext4: app, impostazioni e file |

Non tocca bootloader (`lk`, `preloader`), `modem`, `nvram`, `nvdata`, `persist`, `protect`: lì ci sono IMEI e
calibrazioni. Il bootloader però **deve essere quello di Android 9**: il kernel Android 9 avviato dal bootloader di
Android 10 va in bootloop (provato sul tablet con la 0.3.3). Per questo prima si rimette il firmware Lenovo
Android 9 con SP Flash Tool (sotto), come chiede anche il port di UBports. Dalla 0.3.4 lo zip controlla il
bootloader e si ferma, senza toccare nulla, se non è quello di Android 9.

## Cosa ti serve

- Il tablet **sbloccato** (`fastboot flashing unlock`, una volta sola) e l'immagine di **TWRP** per il TB-X606.
- Il firmware Lenovo **Android 9** `TB-X606X_S100109_200412_BMP.zip` (da
  [lolinet](https://mirrors-obs-1.lolinet.com/firmware/lenowow/2020/Tab_M10_FHD_Plus_2nd_Gen/TB-X606X/)) e
  **SP Flash Tool** per Linux o Windows (versione 5.x).
- Batteria sopra il 50%, cavo USB-C dati, `adb` sul computer (Mac: `brew install android-platform-tools`).
- Lo zip `horizon-os-tablet-VERSIONE-X606X-twrp.zip` e il suo `.sha256` dalle
  [release](https://github.com/HorizonDEV-sbx/Horizon-OS-Tablet/releases) (o dalla build, in `work/out/`).
- Salva foto e documenti: verranno cancellati.

Controlla lo zip:

```bash
shasum -a 256 -c horizon-os-tablet-0.3.4-X606X-twrp.zip.sha256
```

## 1. Firmware Android 9 con SP Flash Tool

Serve una volta sola (e fa uscire anche da un bootloop: SP Flash Tool lavora a tablet spento).

1. Scompatta `TB-X606X_S100109_200412_BMP.zip` in una cartella.
2. Su Linux: ferma ModemManager, che altrimenti si prende la porta del tablet, e avvia SP Flash Tool da root:
   ```bash
   sudo systemctl stop ModemManager
   ```
   ```bash
   sudo ./flash_tool.sh
   ```
3. In SP Flash Tool, scheda **Download**:
   - *Download-Agent*: `MTK_AllInOne_DA_6765.bin` (dalla cartella del firmware);
   - *Scatter-loading File*: `MT6765_Android_scatter.txt`;
   - *Authentication File* (se lo chiede, anche in *Options*): `auth_sv5.auth`;
   - nella riga **recovery** fai doppio clic sulla posizione e scegli la tua **immagine di TWRP** al posto di
     `recovery.img`: così TWRP è già pronto alla fine.
4. Scegli **Download Only**. **Mai** *Format All + Download*: cancellerebbe NVRAM (IMEI, calibrazioni) e lo sblocco.
5. Premi **Download**, poi collega il tablet spento (o in bootloop: SP Flash Tool lo prende al riavvio). Se non lo
   vede, collegalo tenendo premuti **volume su + volume giù**.
6. Alla spunta verde scollega il tablet e accendilo: deve partire Android 9 (il primo avvio dura qualche minuto).
   Se parte, il tablet è a posto e si può installare Horizon.

Se SP Flash Tool rifiuta l'autenticazione, l'alternativa libera è [mtkclient](https://github.com/bkerler/mtkclient).

### Dal Mac (senza SP Flash Tool)

SP Flash Tool non esiste per macOS: si usa [mtkclient](https://github.com/bkerler/mtkclient) (libero, Python).
Scrive le stesse partizioni di *Download Only* tranne il **preloader** (il file Lenovo non ha l'intestazione che
SP Flash Tool gli aggiunge: resta quello che c'è) e la **recovery** (così TWRP resta). Prima salva una copia di
bootloader, kernel, IMEI e calibrazioni in `work/backup-tablet-DATA/` e controlla che ogni immagine entri.

```bash
brew install libusb
```
```bash
git clone --depth 1 https://github.com/bkerler/mtkclient work/mtkclient
```
```bash
python3 -m venv work/mtkvenv && work/mtkvenv/bin/pip install pyusb pycryptodome pycryptodomex colorama pyserial capstone unicorn keystone-engine
```
```bash
./build.sh vendor && ./build.sh android9
```
```bash
tools/flash-android9-mac.sh
```

mtkclient importa `mfusepy`, che senza macFUSE si ferma: se non vuoi installare macFUSE, metti in
`work/mtkvenv` un `mfusepy.py` vuoto con le classi `Operations`, `LoggingMixIn` e `FUSE` (serve solo a montare il
tablet come disco, qui non si usa).

## 2. Installazione con TWRP

1. Copia lo zip sul tablet (scheda SD o memoria interna), oppure tienilo sul computer per `adb sideload`.
2. Spegni il tablet e avvia TWRP (accensione + volume su).
3. **Install** → scegli lo zip → scorri per confermare. Oppure **Advanced → ADB Sideload** e dal computer:

```bash
adb sideload horizon-os-tablet-0.3.4-X606X-twrp.zip
```

4. Lo zip controlla che sia un TB-X606X, che ogni file entri nella sua partizione e le impronte di ogni file;
   solo dopo formatta i dati e scrive le partizioni, sistema compreso (qualche minuto).
   Se qualcosa non va si ferma prima di toccare il tablet e scrive il motivo: annotalo.
5. **Reboot → System**. Se TWRP propone di installare la sua app: **no**. Il primo avvio dura qualche minuto,
   poi parte Horizon Setup.

Se TWRP non riesce a formattare i dati da solo, lo zip si ferma senza toccare nulla: in TWRP fai
**Wipe → Format Data** (scrivi `yes`) e installa di nuovo lo zip.

## Aggiornamenti

Apri **Aggiornamenti** (o Impostazioni → Horizon): l'app cerca `horizon-os-tablet-update-VERSIONE.tar` nelle
release di GitHub, oppure nella cartella **Download** se ce lo copi a mano. Un servizio di sistema controlla la
firma Ed25519 e la versione: un file modificato o non firmato non viene installato. Al riavvio l'initramfs
scrive il sistema nuovo (e il kernel); se si spegne a metà, al riavvio successivo ricomincia; app, impostazioni e file restano.

## Problemi noti

- **Il primo avvio sul tablet vero non è ancora riuscito.** Con il bootloader di Android 10 si va in bootloop:
  per questo ora serve il firmware Android 9 (sopra). Restano da provare il sistema nella partizione `system` e la
  barra a pillola dentro Lomiri.
- Fotocamere, GPS, modem LTE e sensori dipendono dai driver Lenovo: probabilmente alcuni non funzionano.
- Le app Flatpak non sono fatte per il tocco: l'App Store mostra prima quelle adatte, ma non tutte funzionano bene
  su Mir/Lomiri.
- Il colore d'accento del PC non si sincronizza ancora (con Horizon Account si sincronizza lo sfondo).
- Waydroid (app Android) è nella base di Ubuntu Touch ma non è configurato.
- L'interfaccia non si può provare in QEMU: Ubuntu Touch 24.04 disegna solo con i driver Android (Halium).

## Tornare ad Android di Lenovo

Con **Lenovo Rescue and Smart Assistant** (LMSA, per Windows): *Rescue* → modello **TB-X606X** →
scarica e installa il firmware originale. Il tablet torna come nuovo (i dati vengono cancellati).
Facoltativo, dopo: `fastboot flashing lock` per richiudere il bootloader, **solo** con il firmware Lenovo
originale installato.

## Come si costruisce

Serve Docker (Mac Apple Silicon o Linux arm64: la build è arm64 nativa, nessuna emulazione).

```bash
git clone --recurse-submodules https://github.com/HorizonDEV-sbx/Horizon-OS-Tablet.git
```

```bash
./build.sh all
```

Passi singoli: `kernel`, `system`, `vendor`, `zip`, `update` (vedi `./build.sh`). I file grandi stanno nel volume
Docker `horizon-tablet-work`; i risultati vanno in `work/out/linux-VERSIONE/`. Ogni download viene annotato con la
sua impronta in `SHA256SUMS` del volume.

**Firmware Lenovo Android 9 (per `vendor`).** Non è nel repository: metti in `work/download/` il pacchetto Lenovo
**Android 9** del TB-X606X (zip o cartella per SP Flash Tool, con `*_Android_scatter.txt`). Nei nomi Lenovo le build
`S1xxxxx` sono Android 9 e le `S3xxxxx` Android 10: serve una `S1`, per esempio `TB-X606X_S100109_200412_BMP.zip`
(la prima, quella che indica il port UBports). LMSA scarica solo l'ultimo firmware (Android 10), quindi il pacchetto
Android 9 va cercato a parte; il port UBports rimanda all'archivio della comunità lolinet. `./build.sh vendor` controlla che `vendor.img` sia davvero Android 9 e del TB-X606
e scrive le impronte in `work/out/linux-VERSIONE/firmware-android9.sha256`.

**Aggiornamenti firmati.** `./build.sh update` firma con `keys/horizon-update.key` (la chiave di Horizon OS, esclusa
da git); il tablet controlla con la chiave pubblica `system/overlay/usr/share/horizon/update-key.pub`.

| Cartella | Cosa contiene |
|---|---|
| `port/` | port UBports del TB-X606: `deviceinfo`, opzioni del kernel, adattamenti, initramfs (aggiornamenti) |
| `build/` | i passi della build (kernel, sistema, vendor, zip, aggiornamento) |
| `system/` | pacchetti in più, file di sistema, modifiche a Lomiri (barra a pillola, Start, orologio, Setup) |
| `apps/` | App Store, Aggiornamenti, Horizon Account (Python + QML con pyotherside) |
| `install/` | lo script dello zip per TWRP |
| `kinect/` | Horizon Kinect (submodule, repo [Horizon-Kinect](https://github.com/HorizonDEV-sbx/Horizon-Kinect)), app Linux in `kinect/linux/` |

## Cosa è stato provato (0.3.0)

- Build completa in Docker sul Mac: kernel e `boot.img`, sistema `ubuntu.img`, zip per TWRP, aggiornamento firmato.
- Tutte le QML di Horizon (barra, Start, orologio, Setup, Impostazioni, App Store, Aggiornamenti) compilate dentro il
  sistema costruito, con i moduli veri di Lomiri.
- App Store e Aggiornamenti: ricerca vera in Flathub e OpenStore, controllo delle release.
- Horizon Kinect per Linux contro un PC finto con un server VNC vero (`kinect/linux/test/kinect-linux-test.sh`).
- Lo zip TWRP in una simulazione con partizioni finte: scrive i file giusti e non tocca il bootloader.
- **Non provato:** tutto sul tablet vero, e l'interfaccia in funzione (serve la grafica del tablet).

## Licenza

[GPL-3.0](LICENSE). Crediti: [UBports](https://ubports.com) (Ubuntu Touch, Lomiri, Halium), il port UBports del
TB-X606 ([lenovo-x606](https://gitlab.com/ubports/porting/community-ports/android9/lenovo-tab-m10-fhd-plus)),
da cui vengono gli adattamenti in `port/overlay` (Apache-2.0), e la comunità XDA del TB-X606.
