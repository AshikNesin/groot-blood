# groot-blood. `make dev` to work on it, `make test` before a commit, `make build` to ship.
NAME := groot-blood
APP := app
BLOOD ?= blood
# pnpm must not swap itself for the version package.json names: that download is blocked in
# some sandboxes.
PNPM ?= npm_config_manage_package_manager_versions=false pnpm_config_pm_on_fail=ignore pnpm

.PHONY: help dev run web web-deps test check build docker clean

help: ## list targets
	@grep -hE '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

dev: web-deps ## the app and the UI together, reloading the UI: open http://localhost:5173
	@trap 'kill 0' INT TERM; \
	$(MAKE) --no-print-directory run & \
	$(PNPM) --dir web dev & \
	wait

run: bin/dev ## the app on :3000 (data/dev.db)
	./bin/dev

bin/dev: $(shell find app $(wildcard groot) -name '*.blood') workspace.blood package.lock
	@mkdir -p bin
	$(BLOOD) build app.main --dev -o bin/dev

web-deps:
	$(PNPM) --dir web install --frozen-lockfile

web: web-deps ## build the UI into web/dist
	$(PNPM) --dir web build

check: ## type-check everything, quickly
	$(BLOOD) check

test: web-deps ## every test: Blood and the UI's types
	$(BLOOD) check
	$(BLOOD) test
	$(PNPM) --dir web typecheck

build: web ## the release binary (bin/app) and the UI (web/dist)
	@mkdir -p bin
	$(BLOOD) build app.main --release -o bin/$(APP)

docker: ## the container image
	docker build -t $(NAME) .

clean:
	rm -rf bin web/dist
