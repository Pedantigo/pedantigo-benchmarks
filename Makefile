# Pedantigo Benchmarks Makefile
# Usage: make bench      # Run benchmarks (count=7)
#        make bench-quick # Quick test (count=3)
#        make setup      # Clone pedantigo to third_party/
#        make vendor     # Vendor dependencies
#        make report     # Generate report from existing output

COUNT ?= 7

.PHONY: bench bench-quick setup vendor report clean help \
        update-pedantigo fmt fmt-check vet lint build test-compile check

# Setup: clone pedantigo
setup:
	./setup.sh

# --- Compile validation (used by pre-commit) ---------------------------------

# Force-refresh third_party/pedantigo to the latest ref without running
# `go mod tidy` (so go.mod/go.sum are never mutated by a compile check).
update-pedantigo:
	bash scripts/update-pedantigo.sh

# gofmt check on tracked Go files only (third_party/ and vendor/ are untracked
# here, so they are naturally excluded).
fmt-check:
	@unformatted="$$(gofmt -l $$(git ls-files '*.go'))"; \
	if [ -n "$$unformatted" ]; then \
		echo "gofmt needed on:"; echo "$$unformatted"; exit 1; \
	fi

# Format tracked Go files in place.
fmt:
	gofmt -w $$(git ls-files '*.go')

vet:
	go vet ./...

# Run golangci-lint (correctness-focused set; config in .golangci.yml).
lint:
	golangci-lint run ./...

build:
	go build ./...

# Compile every package AND its test files (the benchmarks live in _test.go)
# without executing any of them.
test-compile:
	go test -run='^$$' -count=1 ./...

# Full validation used by pre-commit: refresh dep, then format check, vet,
# lint, build, and compile tests — format BEFORE lint, matching the pedantigo
# and smritea-cloud pre-commit sequences.
check: update-pedantigo fmt-check vet lint build test-compile
	@echo "All benchmark checks passed."

# Vendor dependencies (run after setup)
vendor: setup
	go mod vendor
	@echo "Vendor complete. Commit vendor/ to repo."

# Run full benchmarks
bench: setup
	./scripts/run-benchmarks.sh $(COUNT)

# Quick test with count=3
bench-quick: setup
	./scripts/run-benchmarks.sh 3

# Generate report from existing benchmark-output.txt
report:
	go run ./cmd/report/main.go < benchmark-output.txt > BENCHMARK.md
	@echo "Generated BENCHMARK.md"

# Clean generated files
clean:
	rm -f benchmark-output.txt BENCHMARK.md
	rm -rf third_party/

# Show help
help:
	@echo "Pedantigo Benchmarks"
	@echo ""
	@echo "Usage:"
	@echo "  make setup          Clone pedantigo to third_party/"
	@echo "  make vendor         Vendor all dependencies"
	@echo "  make bench          Run benchmarks (count=7)"
	@echo "  make bench-quick    Quick test (count=3)"
	@echo "  make report         Generate report from existing output"
	@echo "  make clean          Remove generated files"
	@echo ""
	@echo "Variables:"
	@echo "  COUNT               Benchmark iterations (default: 7)"
