.PHONY: infra-up infra-down db-migrate api-dev web-dev driver-analyze passenger-analyze

infra-up:
	docker compose up -d

infra-down:
	docker compose down

db-migrate:
	docker exec -i vndrivez_postgres psql -U vndrivez -d vndrivez_db < backend-api/migrations/001_initial_schema.sql
	docker exec -i vndrivez_postgres psql -U vndrivez -d vndrivez_db < backend-api/migrations/002_seed_data.sql

api-dev:
	cd backend-api && cargo run

web-dev:
	cd web-admin && npm run dev -- --port 3008

driver-analyze:
	cd mobile/apps/driver_app && flutter analyze

passenger-analyze:
	cd mobile/apps/passenger_app && flutter analyze
