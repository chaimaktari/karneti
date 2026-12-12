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
