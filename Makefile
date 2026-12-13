# On Windows, make would run recipes with cmd.exe; use Git's POSIX sh (8.3 path: make cannot take spaces here).
ifeq ($(OS),Windows_NT)
SHELL := C:/PROGRA~1/Git/usr/bin/sh.exe
endif

COMPOSE := docker compose -f infra/docker-compose.yml --env-file infra/.env

.PHONY: dev down logs clean

# Build the backend image and start it with PostgreSQL (+ mailpit) in containers.
dev: infra/.env
	$(COMPOSE) up -d --build --wait
	@echo "Backend: http://localhost:8080  |  Mailpit: http://localhost:8025"

# First run only: dev env file with random secrets (never committed, see .gitignore).
infra/.env:
	sed -e "s|^DB_PASSWORD=.*|DB_PASSWORD=$$(openssl rand -hex 16)|" \
	    -e "s|^KARNETI_JWT_SECRET=.*|KARNETI_JWT_SECRET=$$(openssl rand -hex 32)|" \
	    -e "s|^KARNETI_OTP_PEPPER=.*|KARNETI_OTP_PEPPER=$$(openssl rand -hex 16)|" \
	    infra/.env.example > $@

down:
	$(COMPOSE) down

logs:
	$(COMPOSE) logs -f backend

clean:
	$(COMPOSE) down -v

# --- Without Docker: backend on this PC with its own PostgreSQL 16 cluster (no postgres password needed) ---
# The cluster lives in infra/pgdata (git-ignored), listens on 127.0.0.1:5433 only, and its only user is
# DB_USER with DB_PASSWORD from infra/.env (scram-sha-256). Your existing PostgreSQL on 5432 is not touched.
.PHONY: db-local db-stop dev-local
JAVA_HOME ?= C:/Program Files/Eclipse Adoptium/jdk-21.0.13.10002-hotspot
PGBIN ?= C:/Program Files/PostgreSQL/16/bin
PGLOCAL := infra/pgdata
PGPORT_LOCAL := 5433
# 8080 is often taken on Windows (e.g. Oracle XE listener), so the local backend uses 8081.
API_PORT_LOCAL ?= 8081
# Fixed port for the Flutter web dev server, so the local backend can allow exactly this origin (CORS).
WEB_PORT_LOCAL ?= 5173

# Creates the cluster and the karneti database the first time, then (re)starts it.
db-local: infra/.env
	. ./infra/.env && export PGPASSWORD="$$DB_PASSWORD" && \
	if [ ! -f $(PGLOCAL)/PG_VERSION ]; then \
	  printf "%s" "$$DB_PASSWORD" > infra/.pwtmp && \
	  "$(PGBIN)/initdb" -D $(PGLOCAL) -U "$$DB_USER" --pwfile=infra/.pwtmp -A scram-sha-256 -E UTF8 --locale=C >/dev/null; \
	  rc=$$?; rm -f infra/.pwtmp; [ $$rc -eq 0 ] || exit $$rc; \
	fi && \
	{ "$(PGBIN)/pg_ctl" -D $(PGLOCAL) status >/dev/null || \
	  "$(PGBIN)/pg_ctl" -D $(PGLOCAL) -l $(PGLOCAL)/server.log -w -o "-p $(PGPORT_LOCAL) -c listen_addresses=127.0.0.1" start; } && \
	{ "$(PGBIN)/createdb" -h 127.0.0.1 -p $(PGPORT_LOCAL) -U "$$DB_USER" karneti 2>/dev/null || true; } && \
	"$(PGBIN)/psql" -h 127.0.0.1 -p $(PGPORT_LOCAL) -U "$$DB_USER" -d karneti -tAc "select 1" >/dev/null && \
	echo "PostgreSQL ready on 127.0.0.1:$(PGPORT_LOCAL), database karneti"

db-stop:
	"$(PGBIN)/pg_ctl" -D $(PGLOCAL) stop

dev-local: db-local
	# Git sh started from PowerShell lacks /usr/bin (uname, dirname) that mvnw needs.
	export PATH="/usr/bin:$$PATH" && set -a && . ./infra/.env && set +a && cd backend && \
	  SERVER_PORT=$(API_PORT_LOCAL) KARNETI_CORS_ORIGINS=http://localhost:$(WEB_PORT_LOCAL) DB_URL=jdbc:postgresql://127.0.0.1:$(PGPORT_LOCAL)/karneti KARNETI_VOICE_DIR=./data/voice KARNETI_COOKIE_SECURE=false \
	  JAVA_HOME="$(JAVA_HOME)" ./mvnw -B spring-boot:run

# Runs the Flutter app (Chrome by default) against the local backend. DEVICE=windows / an Android id also work.
.PHONY: app-local
FLUTTER ?= C:/Users/ktari/flutter/bin/flutter
DEVICE ?= chrome
app-local:
	export PATH="/usr/bin:$$PATH" && cd app && "$(FLUTTER)" run -d $(DEVICE) --web-port $(WEB_PORT_LOCAL) --dart-define=API_BASE_URL=http://localhost:$(API_PORT_LOCAL)
