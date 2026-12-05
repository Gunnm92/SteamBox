# Profil d'installation (25/09) : profiles/<PROFILE>/ porte tout ce qui est
# propre à un déploiement — registre et commande docker (profile.mk),
# override compose (GPU, volumes) et variables du conteneur (env). Choix du
# profil : make <cible> PROFILE=<nom>, ou une fois pour toutes dans local.mk
# (non versionné) : PROFILE = <nom>.
-include local.mk
PROFILE      ?= example
-include profiles/$(PROFILE)/profile.mk

REGISTRY     ?=
IMAGE        ?= steambox
TAG          ?= latest
GITHUB_TOKEN ?=
FULL_IMAGE   = $(if $(REGISTRY),$(REGISTRY)/)$(IMAGE):$(TAG)
# PUSH_REGISTRY (01/11) : adresse par laquelle make push ENVOIE l'image, si
# elle diffère de REGISTRY (celle que tirent les déploiements) — typiquement
# le même registre joint en direct sur le LAN plutôt que par son nom public.
# PUSH_INSECURE=1 : ce registre parle HTTP (registry.insecure de BuildKit).
PUSH_REGISTRY ?= $(REGISTRY)
PUSH_INSECURE ?=
PUSH_IMAGE   = $(PUSH_REGISTRY)/$(IMAGE):$(TAG)
comma        := ,
DOCKER       ?= docker
COMPOSE      = STEAMBOX_IMAGE=$(FULL_IMAGE) $(DOCKER) compose \
                 --file docker-compose.yml \
                 --file profiles/$(PROFILE)/compose.override.yml
# --pull (15/11) : base cachyos-v3:latest revérifiée à chaque build (sinon
# le démon réutilise la copie locale, aussi vieille soit-elle).
BUILDX       = $(DOCKER) buildx build \
                 --builder default --pull \
                 --platform linux/amd64 \
                 --provenance=false --sbom=false

BUILD_ARGS   += --build-arg BUILD_DATE="$(shell date -u +%Y-%m-%dT%H:%M:%SZ)"

# GITHUB_TOKEN passé en secret BuildKit (audit C1, 05/09), plus en
# --build-arg : un build-arg consommé par un RUN reste lisible en clair
# dans l'historique de l'image pour toujours (confirmé en direct, token
# révoqué suite à cet incident) — un secret n'est monté que le temps du
# RUN qui le demande explicitement (--mount=type=secret,id=github_token
# côté Dockerfile) et n'apparaît jamais dans aucune couche. env=GITHUB_TOKEN
# lit la valeur depuis la variable d'environnement du process make, jamais
# depuis un fichier sur disque.
ifdef GITHUB_TOKEN
BUILD_ARGS  += --secret id=github_token,env=GITHUB_TOKEN
endif

# Batocera ES et freeimage (05/12) : release de Gunnm92/batocera-es (dépôt
# à part, ex-Dockerfile.prebuilt), téléchargés au lieu d'être recompilés.
# Dernière release résolue ici, comme pour Sunshine ci-dessous ; make push
# ES_TAG=batocera-es-AAAAMMJJ-HHMM pour revenir en arrière.
ES_TAG ?= $(shell git ls-remote --tags --refs https://github.com/Gunnm92/batocera-es.git 'batocera-es-*' 2>/dev/null | sed 's|.*refs/tags/||' | sort -V | tail -1)
ifneq ($(ES_TAG),)
BUILD_ARGS   += --build-arg ES_TAG=$(ES_TAG)
endif
# Sunshine vient de la release de Gunnm92/sunshine-ds. Dernière release
# résolue ici (23/11) et passée en argument : vide, l'étape d'installation de
# Sunshine restait identique d'un build à l'autre et pouvait être reprise du
# cache avec l'ancien binaire. make push SUNSHINE_DS_TAG=<tag> pour en fixer
# une autre.
SUNSHINE_DS_TAG ?= $(shell git ls-remote --tags --refs https://github.com/Gunnm92/sunshine-ds.git 'sunshine-ds-*' 2>/dev/null | sed 's|.*refs/tags/||' | sort -V | tail -1)
ifneq ($(SUNSHINE_DS_TAG),)
BUILD_ARGS   += --build-arg SUNSHINE_DS_TAG=$(SUNSHINE_DS_TAG)
endif
# Moonshine (serveur de streaming par défaut, 02/12) : release de
# Gunnm92/moonshine-ds, résolue ici pour la même raison (tags v<moonshine>-ds<n>).
MOONSHINE_DS_TAG ?= $(shell git ls-remote --tags --refs https://github.com/Gunnm92/moonshine-ds.git 'v*-ds*' 2>/dev/null | sed 's|.*refs/tags/||' | sort -V | tail -1)
ifneq ($(MOONSHINE_DS_TAG),)
BUILD_ARGS   += --build-arg MOONSHINE_DS_TAG=$(MOONSHINE_DS_TAG)
endif
# Wine 32 bits (wine-tkg de Kron4ek/Wine-Builds) : vide = release la plus
# récente qui publie l'archive staging-tkg-amd64 ; make push WINE32_TAG=11.20
# pour en fixer une.
ifneq ($(WINE32_TAG),)
BUILD_ARGS   += --build-arg WINE32_TAG=$(WINE32_TAG)
endif
.PHONY: build push run stop logs clean lint help

# Fichiers shell du dépôt : scripts de session/init, outils de build, et
# les "run" s6 (shebang with-contenv, non reconnu par shellcheck d'où -s bash).
SHELL_FILES  = root-cachyos/scripts root-cachyos/build root-cachyos/usr/local/bin \
               root-cachyos/etc/s6-overlay/s6-rc.d

# Seul Dockerfile restant depuis le pivot Waybox -> SteamBox (Dockerfile et
# Dockerfile.ubuntu supprimés — plus de variante webstation/Debian ni
# Ubuntu, uniquement CachyOS/Arch + KWin/Plasma Wayland).
# Contexte "." : les COPY du Dockerfile sont relatifs à la racine de ce
# dépôt. Le contexte est filtré par Dockerfile.cachyos.dockerignore
# (nommage par-Dockerfile requis par BuildKit — audit 31/08).
build:
	$(BUILDX) $(BUILD_ARGS) \
		--file Dockerfile.cachyos \
		--tag $(FULL_IMAGE) \
		--load \
		.

push:
	@test -n "$(REGISTRY)" || { echo "REGISTRY vide : à définir dans profiles/$(PROFILE)/profile.mk ou make push REGISTRY=..."; exit 1; }
	$(BUILDX) $(BUILD_ARGS) \
		--file Dockerfile.cachyos \
		--output type=image,name=$(PUSH_IMAGE),push=true$(if $(PUSH_INSECURE),$(comma)registry.insecure=true) \
		.

run:
	$(COMPOSE) up -d

stop:
	$(COMPOSE) down

logs:
	$(COMPOSE) logs -f

clean:
	$(COMPOSE) down --rmi local --volumes

# Lint (audit 22/09) — shellcheck + hadolint via leurs images officielles,
# rien à installer localement. Les fichiers passent par stdin (tar), pas par
# un bind mount : le démon Docker est joint via docker-socket-proxy, un
# chemin local n'existerait pas de son côté. Sévérité "warning" pour
# shellcheck (bugs probables, pas le style). Règles hadolint écartées, en
# connaissance de cause :
#   DL3059  RUN consécutifs — un RUN par composant est voulu (cache, lisibilité)
#   DL4006  pipefail — chaque "curl | grep" vérifie explicitement un résultat
#           vide ; un pipefail global ferait échouer au hasard les
#           "grep | head -1" (SIGPIPE sur grep)
#   DL3003  cd dans un RUN — uniquement dans des dossiers /tmp jetables
#   DL3010  ADD pour les archives — le thème est patché juste après extraction
#   DL3013  versions pip épinglées — contraire à la politique "tout à jour à
#           chaque rebuild" du projet
lint:
	tar -c $(SHELL_FILES) | $(DOCKER) run --rm -i --entrypoint sh koalaman/shellcheck-alpine:stable -c \
		'mkdir /w && cd /w && tar -x && find . -type f \( -name "*.sh" -o -name run -o -path "*/build/*" -o -path "*/usr/local/bin/*" \) \
		| sort | xargs shellcheck -s bash -S warning'
	$(DOCKER) run --rm -i hadolint/hadolint hadolint --no-color --failure-threshold warning \
		--ignore DL3059 --ignore DL4006 --ignore DL3003 --ignore DL3010 --ignore DL3013 \
		- < Dockerfile.cachyos

help:
	@echo "Targets:"
	@echo "  lint     shellcheck + hadolint (via Docker)"
	@echo "  build    Build l'image localement (--load)"
	@echo "  push     Build + push vers $(PUSH_REGISTRY)$(if $(filter-out $(REGISTRY),$(PUSH_REGISTRY)), (tiree ensuite via $(REGISTRY)))"
	@echo "  run      docker compose up -d"
	@echo "  stop     docker compose down"
	@echo "  logs     Suivre les logs du conteneur"
	@echo "  clean    Arret + suppression image locale + volumes"
	@echo ""
	@echo "Variables (override avec make VAR=val):"
	@echo "  PROFILE        $(PROFILE)  (profiles/$(PROFILE)/)"
	@echo "  REGISTRY       $(REGISTRY)"
	@echo "  PUSH_REGISTRY  $(PUSH_REGISTRY)$(if $(PUSH_INSECURE),  (HTTP))"
	@echo "  IMAGE          $(IMAGE)"
	@echo "  TAG            $(TAG)"
	@echo "  GITHUB_TOKEN   (non defini si vide)"
	@echo "  ES_TAG         $(if $(ES_TAG),$(ES_TAG),(derniere release batocera-es))"
	@echo "  WINE32_TAG     $(if $(WINE32_TAG),$(WINE32_TAG),(derniere release staging-tkg))"
	@echo "  SUNSHINE_DS_TAG             $(if $(SUNSHINE_DS_TAG),$(SUNSHINE_DS_TAG),(derniere release sunshine-ds))"
	@echo "  MOONSHINE_DS_TAG            $(if $(MOONSHINE_DS_TAG),$(MOONSHINE_DS_TAG),(derniere release moonshine-ds))"
