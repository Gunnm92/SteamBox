#!/bin/bash
# Autostart de la session Plasma du bureau navigateur (24/11,
# /etc/xdg/autostart/steambox-desktop-session.desktop) : publie ce dont les
# scripts lancés hors du bureau ont besoin pour y ouvrir une fenêtre —
# l'environnement de la session (steambox-desktop-session.env, lu par
# desktop_session_env) et le DISPLAY de son Xwayland (steambox-desktop-display,
# lu par desktop_display). Pendant de kwin-stream-session.sh pour le
# streaming. Le WAYLAND_DISPLAY de KWin (premier libre choisi par le wrapper) n'est ainsi
# écrit en dur nulle part.
#
# Écrit dans un .tmp puis renommé : un lecteur ne voit jamais un fichier à
# moitié écrit.
R="${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR absent}"

{
    for v in DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS XDG_CURRENT_DESKTOP XAUTHORITY; do
        printf '%s=%s\n' "${v}" "${!v:-}"
    done
} > "${R}/steambox-desktop-session.env.tmp" \
    && mv -f "${R}/steambox-desktop-session.env.tmp" "${R}/steambox-desktop-session.env"

/usr/local/bin/scripts/note-display.sh desktop

# Activité courante (05/12) : kactivitymanagerd, activé par le bus (sans
# systemd ni ksmserver pour la choisir), démarre sans activité courante quand
# kactivitymanagerdrc n'a pas de [main] currentActivity — c'est le cas
# depuis le 27/08. Il jette alors tous les événements d'ouverture : « Fichiers
# récents » et « Emplacements récents » de Dolphin, et les récents du lanceur,
# restent vides. La première activité est choisie seulement si aucune ne l'est.
if [ -z "$(qdbus6 org.kde.ActivityManager /ActivityManager/Activities CurrentActivity 2>/dev/null)" ]; then
    act=$(qdbus6 org.kde.ActivityManager /ActivityManager/Activities ListActivities 2>/dev/null | head -n1)
    [ -n "${act}" ] && qdbus6 org.kde.ActivityManager /ActivityManager/Activities \
        SetCurrentActivity "${act}" >/dev/null 2>&1
fi
true
