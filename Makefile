.PHONY: help test coverage format format-check lint dialyzer check clean deps docs install shell bump-version

# Default target
help:
	@echo "Utex - Elixir utility library"
	@echo ""
	@echo "Available targets:"
	@echo "  make test              Run all tests"
	@echo "  make coverage          Run tests and check 90% coverage threshold"
	@echo "  make format            Auto-format code (exalign available as dependency)"
	@echo "  make format-check      Check code formatting (no changes)"
	@echo "  make lint              Run credo linter"
	@echo "  make dialyzer          Run static type analysis (dialyzer)"
	@echo "  make check             Run all checks (format, lint, dialyzer, tests, coverage)"
	@echo "  make docs              Generate documentation"
	@echo "  make deps              Fetch dependencies"
	@echo "  make clean             Clean build artifacts"
	@echo "  make install           Install mix dependencies"
	@echo "  make shell             Open interactive Elixir shell"
	@echo "  make bump-version      Bump patch version (or VSN=X.Y.Z for specific, TAG=1 to create tag)"
	@echo "  make help              Show this help message"

test:
	mix test

coverage: test
	@echo ""
	@echo "Checking coverage threshold (90% minimum)..."
	mix check_coverage

format:
	mix format

format-check:
	mix format --check-formatted

dialyzer:
	@echo "Running dialyzer (static type analysis)..."
	@mix dialyzer

lint:
	@echo "Running credo linter..."
	@mix credo

check: format-check lint dialyzer test coverage
	@echo ""
	@echo "✓ All checks passed!"

docs:
	mix docs

deps:
	mix deps.get

clean:
	mix clean

install: deps

shell:
	iex -S mix

bump-version:
	@CURRENT=$$(grep -oP 'version: "\K[^"]+' mix.exs); \
	if [ -z "$(VSN)" ]; then \
		MAJOR=$${CURRENT%.*.*}; \
		MINOR=$${CURRENT#*.}; MINOR=$${MINOR%.*}; \
		PATCH=$${CURRENT##*.}; \
		NEW_VERSION="$$MAJOR.$$MINOR.$$((PATCH + 1))"; \
	else \
		NEW_VERSION="$(VSN)"; \
	fi; \
	echo "Bumping version from $$CURRENT to $$NEW_VERSION"; \
	sed -i "s/version: \"$$CURRENT\"/version: \"$$NEW_VERSION\"/" mix.exs; \
	mix format mix.exs 2>/dev/null || true; \
	git add mix.exs; \
	git commit -m "Bump version to $$NEW_VERSION"; \
	if [ "$(TAG)" = "1" ]; then \
		git tag "$$NEW_VERSION"; \
		echo "✓ Version bumped to $$NEW_VERSION"; \
		echo "✓ Tag created: $$NEW_VERSION"; \
		echo ""; \
		echo "To push: git push origin main && git push origin $$NEW_VERSION"; \
	else \
		echo "✓ Version bumped to $$NEW_VERSION"; \
		echo ""; \
		echo "To create tag and push: make bump-version VSN=$$NEW_VERSION TAG=1"; \
	fi
