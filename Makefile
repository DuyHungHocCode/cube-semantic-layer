# ============================================================
# Synthea-Cube-Analytics — Makefile
# ============================================================

.PHONY: help up down restart logs status reset-db psql cube adminer all init-db init-stg init-source load-source load-raw load-dm load-nt load-ls load-bh load-tt load-ha transform quality schemas tables cube-test semantic-static semantic-test

.DEFAULT_GOAL := help

# ------------------------------------------------------------
# Infrastructure
# ------------------------------------------------------------
up: ## Start all services (postgres + cube + adminer)
	@docker compose up -d
	@echo ""
	@echo "Waiting for services..."
	@sleep 3
	@$(MAKE) status

down: ## Stop all services
	@docker compose down
	@echo "All services stopped."

restart: ## Restart all services
	@docker compose restart
	@echo "All services restarted."

logs: ## Tail logs from all services
	@docker compose logs -f

logs-postgres: ## Tail PostgreSQL logs only
	@docker compose logs -f postgres

logs-cube: ## Tail Cube logs only
	@docker compose logs -f cube

status: ## Show service status
	@echo ""
	@echo "=== Service Status ==="
	@docker compose ps
	@echo ""
	@echo "=== Access Points ==="
	@echo "  PostgreSQL:    localhost:5432  (user: synthea, db: synthea)"
	@echo "  Cube API:      http://localhost:4000"
	@echo "  Cube Playground: http://localhost:3000"
	@echo "  Adminer:       http://localhost:8080"
	@echo ""
	@echo "  Adminer login:  System=PostgreSQL, Server=postgres"
	@echo "                  User=synthea, Password=synthea_pass, DB=synthea"

# Database commands use docker exec to run psql inside the container.
# No need to install psql on host.
DB_CMD = docker exec -i synthea-postgres psql -v ON_ERROR_STOP=1 -U synthea -d synthea

# ------------------------------------------------------------
# Database
# ------------------------------------------------------------
reset-db: down ## Reset database (wipe ALL data!)
	@docker compose down -v
	@docker compose up -d postgres
	@echo "Waiting for PostgreSQL..."
	@sleep 5
	@$(MAKE) status
	@echo "Database reset complete."

init-db: ## Initialize schemas + create source tables
	@echo "=== Initializing schemas ==="
	@$(DB_CMD) -f /db/00_init_schemas.sql
	@echo "=== Creating source tables ==="
	@$(DB_CMD) -f /db/source/01_create_source_tables.sql
	@echo "Database initialized."

psql: ## Open psql shell in the database
	@docker exec -it synthea-postgres psql -U synthea -d synthea

schemas: ## List all schemas
	@$(DB_CMD) -c "\dn"

tables: ## List all tables with row counts
	@$(DB_CMD) -c "SELECT schemaname, tablename, n_live_tup AS rows FROM pg_stat_user_tables ORDER BY schemaname, tablename;"

# ------------------------------------------------------------
# Ingestion (CSV → source)
# ------------------------------------------------------------
init-source: ## Create source tables only
	@$(DB_CMD) -f /db/source/01_create_source_tables.sql

load-source: ## Load all CSV files into source tables (full reload)
	@echo "=== Loading CSV data into source schema ==="
	@$(DB_CMD) -f /db/source/02_load_source_data.sql

load-raw: init-source load-source ## Full source ingestion: create tables + load CSV

# ------------------------------------------------------------
# Transformation (source → stg → product)
# ------------------------------------------------------------
init-stg: ## Create staging tables (29 tables in stg schema)
	@echo "=== Creating staging tables ==="
	@$(DB_CMD) -f /db/stg/03_create_stg_tables.sql
	@echo "=== Verification ==="
	@$(DB_CMD) -c "SELECT schemaname, count(*) AS table_count FROM pg_tables WHERE schemaname = 'stg' GROUP BY schemaname;"

load-dm: ## Load catalog/danh mục data (dm_* tables)
	@echo "=== Loading danh mục ==="
	@$(DB_CMD) -f /db/stg/04_load_dm.sql

load-nt: ## Load nền tảng data (nt_* tables)
	@echo "=== Loading nền tảng ==="
	@$(DB_CMD) -f /db/stg/05_load_nt.sql

load-ls: ## Load lâm sàng data (ls_* tables)
	@echo "=== Loading lâm sàng ==="
	@$(DB_CMD) -f /db/stg/06_load_ls.sql

load-bh: ## Load bảo hiểm data (bh_* tables)
	@echo "=== Loading bảo hiểm ==="
	@$(DB_CMD) -f /db/stg/07_load_bh.sql

load-tt: ## Load thanh toán data (tt_* tables)
	@echo "=== Loading thanh toán ==="
	@$(DB_CMD) -f /db/stg/08_load_tt.sql

load-ha: ## Load hình ảnh data (ha_* tables)
	@echo "=== Loading hình ảnh ==="
	@$(DB_CMD) -f /db/stg/09_load_ha.sql

transform: ## Build staging and product for Core Analytics
	@echo "=== Creating staging tables ==="
	@$(DB_CMD) -f /db/stg/03_create_stg_tables.sql
	@echo "=== Loading staging catalogs ==="
	@$(DB_CMD) -f /db/stg/04_load_dm.sql
	@echo "=== Loading staging core entities ==="
	@$(DB_CMD) -f /db/stg/05_load_nt.sql
	@echo "=== Loading staging clinical events ==="
	@$(DB_CMD) -f /db/stg/06_load_ls.sql
	@echo "=== Building Core Analytics dimensions ==="
	@$(DB_CMD) -f /db/product/04_create_dim_tables.sql
	@echo "=== Building product facts ==="
	@$(DB_CMD) -f /db/product/05_create_fact_tables.sql

quality: ## Run Core Analytics quality gates
	@echo "=== Running Core Analytics quality gates ==="
	@$(DB_CMD) -f /db/product/06_quality_checks.sql

# ------------------------------------------------------------
# Cube
# ------------------------------------------------------------
cube: ## Show Cube access URLs
	@echo "Cube API:       http://localhost:4000/cubejs-api/v1"
	@echo "Cube Playground: http://localhost:3000"
	@echo "Cube Readyz:    http://localhost:4000/readyz"

cube-test: ## Test Cube API health
	@curl -s http://localhost:4000/readyz || echo "Cube not ready yet. Wait a few seconds and retry."

semantic-static: ## Validate Cube YAML structure and join paths without services
	@python3 scripts/validate_semantic_models.py

semantic-test: ## Reconcile Cube API metrics with product SQL (services must be ready)
	@RUN_CUBE_INTEGRATION=1 python3 -m pytest -q tests/test_cube_queries.py

# ------------------------------------------------------------
# Full Pipeline
# ------------------------------------------------------------
all: up load-raw transform quality ## Full setup through Core Analytics quality gates
	@echo "Core Analytics pipeline completed."

# ------------------------------------------------------------
# Help
# ------------------------------------------------------------
help: ## Show this help
	@echo ""
	@echo "Synthea-Cube-Analytics — Available Commands"
	@echo "============================================"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' Makefile | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'
	@echo ""
