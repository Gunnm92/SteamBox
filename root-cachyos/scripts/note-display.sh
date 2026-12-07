#!/bin/bash
# Note le DISPLAY du Xwayland du bureau Plasma (22/11) : appelé par
# desktop-session.sh, qui le lui fournit (Xwayland à la demande, mais numéro
# déjà réservé). $1 : desktop (seule session depuis le retrait de Sunshine,
# 07/12, qui avait aussi « stream » pour son KWin). Lu par desktop_display
# (steambox-env.sh).
printf '%s' "${DISPLAY:-}" > "${XDG_RUNTIME_DIR}/steambox-${1:?usage: note-display.sh desktop}-display"
