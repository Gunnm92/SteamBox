# Done

## TASK-009: Suppression de Sunshine : Moonshine seul serveur de streaming, scripts revus pour Moonshine
**Priority:** P1
**Updated:** 2026-12-07 21:44

Décision utilisateur du 07/12 : Moonshine fonctionne très bien, Sunshine (sunshine-ds, KWin de streaming, dongle HDMI, Avahi, STREAM_SERVER) est retiré de l'image. Revoir au passage les scripts restants pour Moonshine.

### Plan

Fait (07/12) :
- Retirés : svc-sunshine, svc-kwin-stream, svc-avahi, init_sunshine.sh et les scripts propres à Sunshine (stream-exec, set/reset-resolution, steam-bigpicture-launch, steam-gamescope-session, drm-output-fb, steam-link-launch, kde-settings, stop-*), paquets sunshine/avahi, SUNSHINE_DS_TAG, STREAM_SERVER/STREAM_OUTPUT/AVAHI_INTERFACE, entrées Steam Link et Réglages de l'écran.
- Gardés pour Moonshine : oneshot init-vhci (attach/detach vhci-hcd au groupe input), 52-ds5-usbip.conf (WirePlumber), jaquettes déplacées dans /usr/share/steambox/moonshine (chemins migrés par init_moonshine.sh), sunshine-desktop.sh → moonshine-desktop-session.sh.
- init_moonshine.sh : KEYBOARD_LAYOUT/VARIANT écrits dans [compositor.keyboard].
- Scripts restants relus (steambox-env, os-session-select, steam-gamescope-launch, svc-*), README, docs, compose, profil Unraid mis à jour ; make lint OK.
- À faire après make push : retirer LIBVIRTUALHID_* du template Unraid, /config/.config/sunshine, rappairage inutile (Moonshine déjà en place).

---
## TASK-008: Applis Moonshine : bus de session privé dans le bac à sable (fin de bus-moonshine pour les applis)
**Priority:** P1
**Updated:** 2026-12-07 21:35

Les services D-Bus activés par les applis de Moonshine (Steam, ES…) le sont par bus-moonshine, dont le dbus-daemon tourne hors du bac à sable : ils démarrent sans le runtime privé ni l'affichage de la session et survivent à sa fermeture (at-spi-bus-launcher orphelin constaté le 07/12). Suite de TASK-007.

### Plan

Fait et validé en direct le 07/12 (scripts copiés dans le conteneur, config de prod migrée ; l'image les aura au prochain make push) :
- scripts/moonshine-app.sh : dbus-run-session + dbus-update-activation-environment --all ; services (at-spi, portail, gvfs) dans le bac à sable, rien ne survit à la session.
- init_moonshine.sh : config par défaut et migration (copie .avant-bus) — Big Picture, ES, scanner Steam, Mode SteamOS (lanceur après moonshine-gamescope) ; stdout/stderr de chaque appli en append dans ~/.cache/moonshine/<appli>.log, .old au-delà de 5 Mo au démarrage.
- bus-moonshine gardé pour Moonshine lui-même.
- Son intermittent pendant les essais (6 lancements) : sans lien avec le lanceur → tâche moonshine-ds.

---
## TASK-007: Bureau Plasma Moonshine : écran noir (kactivitymanagerd hors bac à sable)
**Priority:** P1
**Updated:** 2026-12-07 21:14

L'entrée « Bureau Plasma » de Moonshine affiche un écran noir. plasmashell abandonne (« kactivitymanagerd is not running ») : bus-moonshine (dbus-daemon de svc-moonshine) l'active HORS du bac à sable, sans WAYLAND_DISPLAY/DISPLAY → Qt abort (SIGABRT). Le runtime privé de moonshine-ds (ds5.3+) rend de toute façon le socket wayland-plasma invisible pour un service activé dehors.

Second défaut : kwin-launch.py écrit des verrous /tmp/.X<n>-lock avec le PID 2 du bac à sable (/tmp partagé), jamais nettoyés → +2 affichages perdus par lancement.

### Plan

Fait et validé en direct le 07/12 (scripts copiés dans le conteneur, l'image les aura au prochain make push) :
- moonshine-desktop.sh : `dbus-run-session` autour de kwin-launch.py, bus privé à la session dans le bac à sable ; kactivitymanagerd/kded6 y tournent et meurent avec la session.
- sunshine-desktop.sh (mode imbriqué) : `dbus-update-activation-environment --all` avant plasmashell.
- kwin-launch.py : vivacité d'un affichage = son socket X (chemin ou abstrait), pas le PID du verrou ; verrou périmé en lecture seule (monté par Moonshine) réutilisé sans en créer un neuf → plus de fuite de verrous.
- Reste ouvert : tout service activé sur bus-moonshine (Steam Big Picture…) démarre hors du bac à sable et lui survit (constaté : at-spi-bus-launcher orphelin).

---
## TASK-006: Nom affiché de Plasma perdu à la recréation du conteneur
**Priority:** P2 | **Tags:** plasma
**Updated:** 2026-12-07 00:04

Signalé le 07/12 (TASK-002) : l'avatar est gardé après la recréation, pas le nom affiché. Aucun fichier `realname` dans `~/.local/state/steambox/AccountsService`, alors que `cont-finish.d/accountsservice` fonctionne lancé à la main (PATH avec /command).

Cause probable : s6 ne lance `cont-finish.d` qu'après l'arrêt de tous les services (6 couches jusqu'à init-system, sans délai d'arrêt), et Docker envoie SIGKILL au bout de 10 s : la sauvegarde n'a jamais lieu.

### Plan

Fait le 07/12 : oneshot `save-accountsservice` (bundle user, dépend d'init-system), `up` = true, `down` = script `save` qui écrit `realname`. Il part dès le début de l'arrêt. `cont-finish.d/accountsservice` retiré, commentaire d'init-system et README mis à jour. Compilation s6-rc vérifiée dans le conteneur (seul legacy-services en dépend), make lint OK. Reste à valider après make push : régler le nom, recréer deux fois (TASK-002).

---
