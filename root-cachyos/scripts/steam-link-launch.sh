#!/bin/bash
# Raccourci de bureau/menu "Steam (Steam Link)" — indépendant de l'entrée
# Sunshine "Steam Big Picture" (apps.json), volontairement laissée telle
# quelle : elle fonctionne déjà bien pour jouer via Moonlight. Ce script
# répond à un besoin différent (demande utilisateur, 07/09) : pouvoir
# utiliser Steam Link EN PLUS de Moonlight (meilleur support manette dans
# certains cas), donc lancer Steam sur le compositeur de streaming
# (wayland-stream) d'une manière compatible avec le flux vidéo propre à Steam Link.
#
# ÉTAT CONNU (24/11) : Steam Link MARCHE sous KWin (le compositeur de streaming
# en DRM, phase 1 KWin) — essai validé à la main le 24/11 : Steam lancé sur le
# bus de streaming (bus-stream, portail KDE) avec XDG_CURRENT_DESKTOP=KDE. Ce
# script reproduit cette session (pas de dbus-run-session : le bus est celui
# de KWin, publié dans steambox-stream-session.env). Les notes du 07/09
# ci-dessous concernent l'ancien labwc headless (retiré le 24/11), gardées
# pour l'historique.
#
# ÉTAT CONNU (07/09) : la connexion Steam Link, l'audio et le protocole de
# stream fonctionnent (bitrate adaptatif, pas de perte de frames anormale —
# confirmé en direct dans les logs Steam), mais le JEU s'affiche en écran
# noir côté client Steam Link (l'overlay Steam, lui, s'affiche
# correctement). Deux approches essayées, même résultat final :
#   - Cette version (portail XDG + PipeWire, voir ci-dessous) : ScreenCast
#     s'enregistre bien après les deux correctifs listés plus bas, mais le
#     buffer GPU (dmabuf) du contenu 3D du jeu ne s'importe pas — limitation
#     documentée de xdg-desktop-portal-wlr avec le pilote propriétaire
#     NVIDIA (projet peu maintenu, surtout testé contre Mesa/AMD/Intel).
#   - Alternative essayée : lancer Steam DANS gamescope (comme "Mode
#     SteamOS", qui a sa propre capture native pour Remote Play/Steam Link,
#     sans passer par le portail) — MÊME résultat, écran noir, confirmé en
#     direct par l'utilisateur. Sunshine/Moonlight, qui capture wayland-1
#     directement via wlr-screencopy (jamais via un chemin PipeWire tiers),
#     fonctionne bien lui, y compris avec gamescope ("Mode SteamOS" marche
#     normalement via Moonlight, confirmé). Le point commun des deux échecs
#     pointe vers quelque chose de plus profond que le portail seul : le
#     backend headless de labwc + NVIDIA semble incapable de fournir des
#     pixels exploitables à quiconque capture autrement que Sunshine
#     lui-même. Piste non explorée faute de temps : forcer un vrai backend
#     DRM plutôt que headless pour gamescope, ou inspecter les logs
#     Vulkan/EGL au moment précis de la capture PipeWire.
#
# Décision utilisateur (07/09) : laissé de côté pour l'instant (Moonlight
# répond au besoin de jeu ; Steam Link reste ouvert pour naviguer la
# bibliothèque/discuter, juste pas pour streamer un jeu). Ce script garde
# la version la plus stable des deux essais (celle-ci ne plante jamais,
# contrairement à la variante gamescope qui a produit une erreur Vulkan
# "vkCreateComputePipelines failed"/NVVM lors des tests en CLI — non
# reproduite via une vraie connexion Sunshine, cause non élucidée).
#
# Steam Link est un flux SÉPARÉ de Sunshine/Moonlight, propre à Steam : il
# passe par xdg-desktop-portal + PipeWire (ScreenCast), jamais par
# wlr-screencopy (ce que Sunshine utilise directement). Deux correctifs
# nécessaires ensemble pour que ScreenCast s'enregistre correctement
# (testés en direct, confirmés par introspection D-Bus ET logs Steam sans
# erreur de portail) :
#   1. Isoler Steam sur son propre bus D-Bus (WAYLAND_DISPLAY=wayland-1),
#      sinon xdg-desktop-portal reste lié à wayland-0 (lancé en premier par
#      wayland-session.sh sur le bus partagé) — Steam parle alors à un
#      portail lié au mauvais bureau, ou pire, xdg-desktop-portal-wlr
#      plante à l'activation D-Bus faute de WAYLAND_DISPLAY dans
#      l'environnement d'activation du bus partagé.
#   2. XDG_CURRENT_DESKTOP=XFCE exporté explicitement avant
#      dbus-run-session — quand xdg-desktop-portal est activé par D-Bus
#      (Steam appelle une méthode, ne le lance jamais lui-même), il hérite
#      de l'environnement du démon D-Bus tout juste forké, pas forcément de
#      celui de Steam. Sans cette variable, xdg-desktop-portal ne trouve
#      aucun fichier de config portail
#      (/etc/xdg-desktop-portal/xfce-portals.conf, voir Dockerfile.cachyos)
#      et n'enregistre jamais l'interface ScreenCast du tout.
set -uo pipefail

XDG_RUNTIME_DIR="/run/user/$(id -u)"
export XDG_RUNTIME_DIR
export WAYLAND_DISPLAY="${XDG_RUNTIME_DIR}/stream/wayland-stream"
# DISPLAY réel du Xwayland du KWin de streaming (22/11, stream_display).
# shellcheck source=steambox-env.sh
. /usr/local/bin/scripts/steambox-env.sh
DISPLAY="$(stream_display)"
export DISPLAY

PIDFILE="${XDG_RUNTIME_DIR}/steam-link-launch.pid"

# Idempotent : un double-clic sur le raccourci (ou un second lancement
# pendant que Steam tourne déjà) ne doit pas relancer Steam — Steam
# lui-même refuse une deuxième instance et se contente de refocus.
if [ -f "${PIDFILE}" ] && kill -0 "$(cat "${PIDFILE}" 2>/dev/null)" 2>/dev/null; then
    exit 0
fi
echo "$$" > "${PIDFILE}"

# Steam part directement sur le bus de KWin (24/11). dbus-run-session
# créerait un bus privé, sans le portail KDE ni la session publiée par
# kwin-stream-session.sh. stream_session_env fixe DBUS_SESSION_BUS_ADDRESS
# (bus-stream) ; refus franc si le fichier manque (pas de dongle, ou KWin
# arrêté par une session Mode SteamOS), pour ne pas lancer Steam sur un bus
# périmé.
if [ "${STREAM_SERVER}" != sunshine ]; then
    echo "[steam-link] STREAM_SERVER=${STREAM_SERVER} : pas de KWin de streaming (Sunshine seulement). Avec Moonshine, Remote Play/Steam Link marche depuis « Steam (Bureau) » sur le bureau navigateur (Selkies)" >&2
    exit 1
fi
if ! stream_session_env; then
    echo "[steam-link] session KWin de streaming absente (steambox-stream-session.env) : dongle HDMI branché ? Relance après le démarrage du compositeur." >&2
    exit 1
fi
export XDG_CURRENT_DESKTOP=KDE
exec steam -gamepadui
