#!/usr/bin/env python3
"""Raccourci manette « quitter le jeu » (service s6 svc-pad-hotkeys depuis le
27/09), équivalent d'evmapy sous Batocera, pour les jeux
lancés par game-launch.sh hors RetroArch (qui gère ses propres raccourcis) :
émulateurs autonomes et jeux Wine (wsquashfs-launcher).

Service permanent plutôt qu'un surveillant par partie : supervisé par s6,
SDL initialisé une seule fois, et base d'un futur équivalent d'evmapy
(fichiers .keys Batocera). game-launch.sh décrit le jeu en cours dans
$XDG_RUNTIME_DIR/steambox-game (pid=, launcher=, rom=) ; sans jeu en cours,
les manettes ne sont pas lues (coût nul entre deux parties).

Lit les manettes via SDL — seule voie qui voyait la DualSense virtuelle
(uhid) de Sunshine ici (pas de hid-playstation dans le noyau Unraid, evdev
muet), et qui lit aussi la DualSense USB/IP de Moonshine — et
sur Start + Select (Options + Share) tenus ensemble — même raccourci partout
depuis le 20/12 (avant : PS + Start), celui du loader d'arcade de RGS et de
RetroArch (init_retroarch.sh) :
  - jeu Wine (launcher=wsquashfs) : SIGUSR1 à wsquashfs-launcher, comme son
    --stop : il arrête Wine, puis finit normalement (sauvegardes, démontage) ;
    les processus Wine encore là après 30 s sont tués ;
  - loader d'arcade de RGS (.squashfs, .windowsloader) : il se ferme lui-même
    sur ce raccourci ; arrêté comme ci-dessous s'il est encore là après 10 s ;
  - sinon : SIGTERM au processus du jeu, SIGKILL 5 s plus tard s'il reste.

Clavier : Alt + F4 (Alt gauche ou droit), lu sur les périphériques
/dev/input qui ont F4 et Alt (claviers réels et clavier virtuel de
Moonlight). Lecture seule : le jeu reçoit aussi les touches.
Même fermeture que la manette. Les claviers sont ouverts en début de
partie et rescannés toutes les 5 s (branchement à chaud).
"""
import array
import ctypes
import fcntl
import os
import select
import signal
import struct
import time

STATE = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "steambox-game")
BACK, START = 4, 6           # SDL_CONTROLLER_BUTTON_BACK (Select / Share) / _START
SELF_EXIT = (".squashfs", ".windowsloader")   # loader de RGS : exit_combo [back, start]
SELF_EXIT_WAIT = 10.0        # délai laissé à sa propre fermeture
LAUNCHER_WAIT = 30.0         # wsquashfs-launcher : jusqu'à 25 s s'il doit forcer
IDLE_POLL = 1.0              # sans jeu : vérifie seulement le fichier d'état
GAME_POLL = 0.05             # en jeu : manettes lues à 20 Hz (un appui naturel
                             # des deux boutons dure ~0,2 s, vu en direct)


def log(msg):
    print(time.strftime("%H:%M:%S ") + "[pad-hotkeys] " + msg, flush=True)


def alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True


def read_state():
    """Jeu en cours décrit par game-launch.sh, ou None (fichier absent ou
    jeu terminé — le fichier périmé est alors supprimé)."""
    try:
        with open(STATE) as f:
            state = dict(line.rstrip("\n").split("=", 1) for line in f if "=" in line)
        pid = int(state.get("pid", "0"))
    except (OSError, ValueError):
        return None
    if pid <= 0 or not alive(pid):
        try:
            os.remove(STATE)
        except OSError:
            pass
        return None
    return pid, state.get("launcher", ""), state.get("rom", "")


def descendants(root):
    """PID de root et de tous ses descendants."""
    children = {}
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            with open(f"/proc/{d}/stat") as f:
                ppid = int(f.read().rpartition(")")[2].split()[1])
        except (OSError, ValueError, IndexError):
            continue
        children.setdefault(ppid, []).append(int(d))
    out = [root]
    for pid in out:
        out += children.get(pid, [])
    return out


def is_launcher(pid):
    """wsquashfs-launcher, ses aides (--serve-image) comprises."""
    try:
        with open(f"/proc/{pid}/cmdline", "rb") as f:
            return b"wsquashfs-launcher" in os.path.basename(f.read().split(b"\0")[0])
    except OSError:
        return False


def is_wine(pid):
    """Programme Windows ou wineserver : le reste (umount, synchronisation des
    sauvegardes lancée par wsquashfs-launcher…) n'est jamais tué."""
    try:
        with open(f"/proc/{pid}/cmdline", "rb") as f:
            name = f.read().split(b"\0")[0].lower()
    except OSError:
        return False
    return name.endswith(b".exe") or os.path.basename(name) == b"wineserver"


def send(pids, sig):
    for p in pids:
        try:
            os.kill(p, sig)
        except OSError:
            pass


def quit_wsquashfs(game):
    """Arrêt par le lanceur lui-même : ne dépend pas de l'emplacement du
    prefix (déplacé le 06/12, l'ancien arrêt par chemin ne fermait plus rien).
    Le signal va aussi à l'étage extérieur du lanceur (espace de noms) et à
    --serve-image, qui l'ignorent (programmes Go sans écoute de SIGUSR1)."""
    pid = game[0]
    send([p for p in descendants(pid) if is_launcher(p)], signal.SIGUSR1)
    end = time.monotonic() + LAUNCHER_WAIT
    while time.monotonic() < end:
        if read_state() != game:
            return
        time.sleep(0.2)
    left = [p for p in descendants(pid) if is_wine(p)]
    if left:
        log(f"jeu encore là : {len(left)} processus Wine tués")
        send(left, signal.SIGKILL)


def quit_game(game):
    pid, launcher, _ = game
    if launcher == "wsquashfs":
        quit_wsquashfs(game)
        return
    try:
        os.kill(pid, signal.SIGTERM)
    except OSError:
        return
    for _ in range(50):
        if not alive(pid):
            return
        time.sleep(0.1)
    try:
        os.kill(pid, signal.SIGKILL)
    except OSError:
        pass


EV_KEY = 1
KEY_F4, KEY_LEFTALT, KEY_RIGHTALT = 62, 56, 100
EVENT = struct.Struct("llHHi")   # struct input_event (64 bits) : temps (2), type, code, value
KBD_RESCAN = 5.0                 # rescan des claviers pendant une partie


def end_game(game, reason):
    log(reason)
    quit_game(game)
    # Pas de double déclenchement pendant la fermeture.
    for _ in range(100):
        if read_state() is None:
            break
        time.sleep(0.1)


def closes_itself(game):
    """Loader de RGS : laisse sa fermeture se faire, sans signal en plus."""
    if not game[2].lower().endswith(SELF_EXIT):
        return False
    end = time.monotonic() + SELF_EXIT_WAIT
    while time.monotonic() < end:
        if read_state() != game:
            log("Start + Select : jeu fermé par son loader")
            return True
        time.sleep(0.1)
    return False


def _key_bits(fd):
    buf = array.array("B", [0] * 96)     # bits EV_KEY, codes 0..767
    fcntl.ioctl(fd, (2 << 30) | (96 << 16) | (ord("E") << 8) | (0x20 + EV_KEY), buf, True)
    return buf


def _has_key(bits, code):
    return bool(bits[code // 8] & (1 << (code % 8)))


def open_keyboards(keyboards):
    """Ajoute les périphériques /dev/input qui ont F4 et Alt (= les claviers)."""
    for d in sorted(os.listdir("/dev/input")):
        path = f"/dev/input/{d}"
        if not d.startswith("event") or path in keyboards:
            continue
        try:
            fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
        except OSError:
            continue
        try:
            bits = _key_bits(fd)
            is_kbd = _has_key(bits, KEY_F4) and (
                _has_key(bits, KEY_LEFTALT) or _has_key(bits, KEY_RIGHTALT))
        except OSError:
            is_kbd = False
        if is_kbd:
            keyboards[path] = fd
            log(f"clavier ouvert : {path}")
        else:
            os.close(fd)


def close_keyboards(keyboards):
    for fd in keyboards.values():
        try:
            os.close(fd)
        except OSError:
            pass
    keyboards.clear()


def alt_f4_pressed(keyboards, alt, wait):
    """Attend au plus `wait` s les touches clavier ; True si F4 est pressé
    alors qu'Alt est tenu. alt : liste à un élément, mémoire entre les appels."""
    if not keyboards:
        time.sleep(wait)
        return False
    ready, _, _ = select.select(list(keyboards.values()), [], [], wait)
    for fd in ready:
        try:
            data = os.read(fd, EVENT.size * 64)
        except BlockingIOError:
            continue
        except OSError:           # périphérique débranché : retiré, le scan le rouvrira s'il revient
            for path, kfd in list(keyboards.items()):
                if kfd == fd:
                    os.close(fd)
                    del keyboards[path]
            continue
        for off in range(0, len(data) - EVENT.size + 1, EVENT.size):
            _, _, typ, code, value = EVENT.unpack_from(data, off)
            if typ != EV_KEY:
                continue
            if code in (KEY_LEFTALT, KEY_RIGHTALT):
                alt[0] = value != 0
            elif code == KEY_F4 and value == 1 and alt[0]:
                return True
    return False


def main():
    sdl = ctypes.CDLL("libSDL2-2.0.so.0")
    sdl.SDL_SetHint(b"SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS", b"1")
    # Sans lui, SDL capte SIGTERM/SIGINT (transformés en événement SDL_QUIT
    # jamais lu ici) : s6-svc -d/-r ne pouvait plus arrêter le service
    # (vérifié le 27/09, SIGTERM sans effet).
    sdl.SDL_SetHint(b"SDL_NO_SIGNAL_HANDLERS", b"1")
    if sdl.SDL_Init(0x200 | 0x2000) != 0:          # JOYSTICK | GAMECONTROLLER
        sdl.SDL_GetError.restype = ctypes.c_char_p
        log(f"SDL_Init a échoué : {sdl.SDL_GetError().decode(errors='replace')}")
        return 1
    sdl.SDL_GameControllerOpen.restype = ctypes.c_void_p
    sdl.SDL_GameControllerGetButton.argtypes = [ctypes.c_void_p, ctypes.c_int]
    sdl.SDL_GameControllerGetAttached.argtypes = [ctypes.c_void_p]
    sdl.SDL_GameControllerClose.argtypes = [ctypes.c_void_p]
    sdl.SDL_GameControllerNameForIndex.restype = ctypes.c_char_p
    log(f"démarré (état : {STATE})")

    pads = {}                 # index SDL → handle, ouverts seulement en jeu
    keyboards = {}            # /dev/input/eventN → fd, claviers ouverts en jeu
    alt = [False]             # Alt tenu (mémoire entre les lectures)
    current = None
    last_scan = 0.0
    while True:
        game = read_state()
        if game is None:
            if current is not None:
                log("fin du jeu")
                for gc in pads.values():
                    sdl.SDL_GameControllerClose(gc)
                pads.clear()
                close_keyboards(keyboards)
                alt[0] = False
                current = None
            time.sleep(IDLE_POLL)
            continue
        if game != current:
            current = game
            log(f"jeu en cours : pid={game[0]} {os.path.basename(game[2]) or '?'}")
            open_keyboards(keyboards)
            last_scan = time.monotonic()
        elif time.monotonic() - last_scan > KBD_RESCAN:   # clavier branché en cours de partie
            open_keyboards(keyboards)
            last_scan = time.monotonic()

        sdl.SDL_PumpEvents()
        for i in range(sdl.SDL_NumJoysticks()):   # manettes branchées en cours de partie
            if i not in pads and sdl.SDL_IsGameController(i):
                gc = sdl.SDL_GameControllerOpen(i)
                if gc:
                    pads[i] = gc
                    log(f"manette {i} ouverte ({sdl.SDL_GameControllerNameForIndex(i).decode(errors='replace')})")
        for i in [i for i, gc in pads.items() if not sdl.SDL_GameControllerGetAttached(gc)]:
            sdl.SDL_GameControllerClose(pads.pop(i))
        if any(sdl.SDL_GameControllerGetButton(gc, BACK) and
               sdl.SDL_GameControllerGetButton(gc, START) for gc in pads.values()):
            if not closes_itself(game):
                end_game(game, "Start + Select : fermeture du jeu")
            continue
        # Attend aussi les touches clavier (GAME_POLL au plus) ; pas de
        # boucle serrée sans clavier ouvert.
        if alt_f4_pressed(keyboards, alt, GAME_POLL):
            end_game(game, "Alt + F4 : fermeture du jeu")
            continue


if __name__ == "__main__":
    raise SystemExit(main())
