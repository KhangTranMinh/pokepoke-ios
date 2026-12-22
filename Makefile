SIM ?= $(shell scripts/simulator.sh)
DEST = platform=iOS Simulator,name=$(SIM)
DERIVED = build/DerivedData
XCB = xcodebuild -derivedDataPath $(DERIVED) -quiet
FORMAT_PATHS = App AppTests UITests Packages scripts

.PHONY: generate format lint build check-prod-clean test-unit test-ui test check clean
generate:
	@command -v xcodegen >/dev/null || { echo "Thiếu xcodegen: brew install xcodegen"; exit 1; }
	xcodegen generate --quiet
format:
	xcrun swift-format format -i -r --parallel $(FORMAT_PATHS)
lint:
	xcrun swift-format lint --strict -r --parallel $(FORMAT_PATHS)
build: generate
	for c in Dev QA Prod; do $(XCB) build -project PokePoke.xcodeproj -scheme PokePoke-$$c -configuration "$$c Debug" -destination 'generic/platform=iOS Simulator' || exit 1; done
test-unit:
	cd Packages/PokePokeKit && xcodebuild -derivedDataPath ../../$(DERIVED) -quiet test -scheme PokePokeKit -destination '$(DEST)'
test-ui: generate
	$(XCB) test -project PokePoke.xcodeproj -scheme PokePoke-Dev -destination '$(DEST)'
test: test-unit test-ui
check-prod-clean: build
	$(XCB) build -project PokePoke.xcodeproj -scheme PokePoke-Prod -configuration "Prod Release" -destination 'generic/platform=iOS Simulator'
	scripts/check-prod-clean.sh
check: lint build check-prod-clean test
	@echo "make check: OK (simulator: $(SIM))"
clean:
	rm -rf build
