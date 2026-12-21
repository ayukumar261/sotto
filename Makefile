# Sotto's development commands. Run `make` or `make help` to list them.

SWIFT_SOURCES := Package.swift Sources Tests

.DEFAULT_GOAL := help
.PHONY: help test format lint clean

help: ## List the commands
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{ printf "  make %-7s %s\n", $$1, $$2 }'

test: ## Run the unit tests
	swift test

format: ## Format every Swift file in place
	swift format --in-place --recursive $(SWIFT_SOURCES)

lint: ## Check formatting and style without changing files
	swift format lint --strict --recursive $(SWIFT_SOURCES)

clean: ## Remove build output
	rm -rf .build
