.PHONY: help \
	run migrate makemigrations shell createsuperuser test coverage lint format format-check seed \
	up down build logs provision \
	drun dmigrate dmakemigrations dshell dtest dcoverage dcreatesuperuser dseed \
	deploy prod-build prod-up prod-down prod-ps prod-logs prod-caddy-logs \
	prod-check prod-shell prod-createsuperuser prod-local \
	ci ci-lint ci-test

help: ## Show this help
	@grep -E '^[a-zA-Z0-9_-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "}; {printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}'

## --- Local (no container, uses .venv via uv) ---
## Talks to Postgres only if DATABASE_URL is reachable from the host;
## otherwise falls back to SQLite (see CLAUDE.md).

run: ## Run the dev server locally
	uv run manage.py runserver

migrate: ## Apply migrations locally
	uv run manage.py migrate

makemigrations: ## Create migrations locally
	uv run manage.py makemigrations

shell: ## Open the Django shell locally
	uv run manage.py shell

createsuperuser: ## Create a superuser locally
	uv run manage.py createsuperuser

test: ## Run tests locally (falls back to SQLite outside docker-compose's network)
	uv run manage.py test

coverage: ## Run tests locally with coverage report
	uv run coverage run manage.py test
	uv run coverage report -m

seed: ## Seed the local database with fake users, posts, and comments
	uv run manage.py seed_posts --clear
	uv run manage.py seed_comments --clear

lint: ## Run ruff lint checks
	uv run ruff check .

format: ## Apply ruff formatting
	uv run ruff format .

format-check: ## Check ruff formatting without writing changes
	uv run ruff format --check .

## --- Docker Compose (app + real Postgres) ---
## --project-directory keeps paths inside docker/*.yml relative to the
## repository root, and lets compose find .env there.

COMPOSE := docker compose -f docker/docker-compose.yml --project-directory .

up: ## Start app + db (foreground)
	$(COMPOSE) up

build: ## Rebuild images and start app + db
	$(COMPOSE) up --build

down: ## Stop and remove containers
	$(COMPOSE) down

logs: ## Tail web service logs
	$(COMPOSE) logs -f web

provision: ## Build, start, and seed the whole application from scratch (migrations run automatically via entrypoint.sh)
	$(COMPOSE) up --build -d
	@sleep 5
	@echo "Waiting for the web service to finish migrations..."
	$(MAKE) dmigrate
	@sleep 5
	@echo "Seeding the database..."
	$(MAKE) dseed
	@echo ""
	@echo "Done. App running at http://localhost:8000"
	@echo "Run 'make dcreatesuperuser' to create an admin account."

drun: ## Ensure containers are up (detached)
	$(COMPOSE) up -d db web

dmigrate: drun ## Apply migrations inside the web container
	$(COMPOSE) exec web python manage.py migrate

dmakemigrations: drun ## Create migrations inside the web container
	$(COMPOSE) exec web python manage.py makemigrations

dshell: drun ## Open the Django shell inside the web container
	$(COMPOSE) exec web python manage.py shell

dcreatesuperuser: drun ## Create a superuser inside the web container
	$(COMPOSE) exec web python manage.py createsuperuser

dtest: drun ## Run tests inside the web container against real Postgres
	$(COMPOSE) exec web python manage.py test --noinput

dcoverage: drun ## Run tests with coverage inside the web container
	$(COMPOSE) exec web coverage run manage.py test --noinput
	$(COMPOSE) exec web coverage report -m

dseed: drun ## Seed the containerized database with fake users, posts, and comments
	$(COMPOSE) exec web python manage.py seed_posts --clear
	$(COMPOSE) exec web python manage.py seed_comments --clear

## --- Production ---
## These targets run the same commands whether you are on your own machine or
## on the server itself. The difference is only RUNNER:
##
##   from your machine (default)  ssh massacote '<command>'
##   on the droplet               sh -c '<command>'
##
## So on the droplet, put this in ~/.bashrc once and every target below works
## without the ssh hop and without repeating the compose flags:
##
##   export RUNNER='sh -c'
##   export RUNNER_TTY='sh -c'
##
## Override the host/path on the command line if they differ, e.g.
##   make deploy DEPLOY_HOST=root@203.0.113.10

DEPLOY_HOST ?= massacote
DEPLOY_PATH ?= /srv/massacote-blog
## The production secrets live outside the git work tree, so that neither
## `git clean -xdf` nor a tar/rsync of the project folder can touch them.
ENV_FILE ?= /etc/massacote/env
COMPOSE_PROD := ENV_FILE=$(ENV_FILE) docker compose -f docker/docker-compose.prod.yml --project-directory . --env-file $(ENV_FILE)
RUNNER ?= ssh $(DEPLOY_HOST)
RUNNER_TTY ?= ssh -t $(DEPLOY_HOST)

deploy: ## Pull and rebuild (migrations + collectstatic run via entrypoint.sh)
	$(RUNNER) 'cd $(DEPLOY_PATH) && git pull --ff-only && $(COMPOSE_PROD) up -d --build'

prod-build: ## Build the production images without starting anything
	$(RUNNER) 'cd $(DEPLOY_PATH) && $(COMPOSE_PROD) build'

prod-up: ## Start the production stack
	$(RUNNER) 'cd $(DEPLOY_PATH) && $(COMPOSE_PROD) up -d'

prod-down: ## Stop the production stack (volumes are kept)
	$(RUNNER) 'cd $(DEPLOY_PATH) && $(COMPOSE_PROD) down'

prod-ps: ## Show the production containers and their health
	$(RUNNER) 'cd $(DEPLOY_PATH) && $(COMPOSE_PROD) ps'

prod-logs: ## Tail web + caddy logs
	$(RUNNER) 'cd $(DEPLOY_PATH) && $(COMPOSE_PROD) logs -f --tail=100 web caddy'

prod-caddy-logs: ## Tail only Caddy's logs (certificate issuance lives here)
	$(RUNNER) 'cd $(DEPLOY_PATH) && $(COMPOSE_PROD) logs -f --tail=100 caddy'

prod-check: ## Run Django's deployment checks against the live settings
	$(RUNNER) 'cd $(DEPLOY_PATH) && $(COMPOSE_PROD) exec -T web python manage.py check --deploy'

prod-shell: ## Open the Django shell
	$(RUNNER_TTY) 'cd $(DEPLOY_PATH) && $(COMPOSE_PROD) exec web python manage.py shell'

prod-createsuperuser: ## Create a superuser
	$(RUNNER_TTY) 'cd $(DEPLOY_PATH) && $(COMPOSE_PROD) exec web python manage.py createsuperuser'

prod-local: ## Build and run the production stack here (needs CADDY_DOMAIN=localhost, DEBUG=False, ENABLE_DEBUG_TOOLBAR=False in .env)
	docker compose -f docker/docker-compose.prod.yml --project-directory . up --build

## --- CI (GitHub Actions, run locally via act) ---

ci: ## Run the full CI workflow locally via act
	act

ci-lint: ## Run only the lint job locally via act
	act -j lint

ci-test: ## Run only the test job locally via act
	act -j test
