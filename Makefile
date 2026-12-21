# Sotto's development commands. Run `make` or `make help` to list them.

SWIFT_SOURCES := Package.swift Sources Tests

.DEFAULT_GOAL := help
.PHONY: help build test run eval format lint clean

help: ## List the commands
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{ printf "  make %-7s %s\n", $$1, $$2 }'

build: ## Build Sotto.app in this folder
	scripts/app.sh

test: ## Run the unit tests
	swift test

run: build ## Rebuild, quit the running copy, and open the new one
	@if pgrep -qx Sotto; then osascript -e 'tell application id "sotto" to quit'; fi
	@while pgrep -qx Sotto; do sleep 0.2; done
	open Sotto.app

eval: Evals/node_modules ## Run the eval against Claude, which bills your Anthropic account
	npm --prefix Evals start -- $(MODELS)

Evals/node_modules: Evals/package-lock.json
	npm --prefix Evals ci
	@touch $@

format: ## Format every Swift file in place
	swift format --in-place --recursive $(SWIFT_SOURCES)

lint: ## Check formatting and style without changing files
	swift format lint --strict --recursive $(SWIFT_SOURCES)

clean: ## Remove build output
	rm -rf .build Sotto.app
