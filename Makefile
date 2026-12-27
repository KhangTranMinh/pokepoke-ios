SIM ?= $(shell scripts/simulator.sh)
DEST = platform=iOS Simulator,name=$(SIM)
DERIVED = build/DerivedData
# Một simulator bật sẵn, không tạo bản sao: nhanh hơn chạy song song trên máy này (docs/scaffold.md §5).
TEST_FLAGS = -destination '$(DEST)' -parallel-testing-enabled NO
# Framework CMP chỉ có arm64; setting của project.yml không áp cho target của package nên truyền ở dòng lệnh.
XCB = xcodebuild -derivedDataPath $(DERIVED) -quiet EXCLUDED_ARCHS=x86_64
# Packages/PokePokeCollection chép từ pokepoke-crossplatform: không format / lint ở đây.
FORMAT_PATHS = App AppTests UITests Packages/PokePokeKit scripts

.PHONY: boot generate format lint build check-prod-clean test-unit test-ui test check check-fast clean
generate:
	@command -v xcodegen >/dev/null || { echo "Thiếu xcodegen: brew install xcodegen"; exit 1; }
	xcodegen generate --quiet
format:
	xcrun swift-format format -i -r --parallel $(FORMAT_PATHS)
lint:
	xcrun swift-format lint --strict -r --parallel $(FORMAT_PATHS)
	scripts/check-structure.sh
build: generate
	for c in Dev QA Prod; do $(XCB) build -project PokePoke.xcodeproj -scheme PokePoke-$$c -configuration "$$c Debug" -destination 'generic/platform=iOS Simulator' || exit 1; done
# Giữ simulator bật giữa các lệnh; tắt: xcrun simctl shutdown all
boot:
	@xcrun simctl bootstatus "$(SIM)" -b > /dev/null
test-unit: boot
	cd Packages/PokePokeKit && xcodebuild -derivedDataPath ../../$(DERIVED) -quiet test -scheme PokePokeKit-Package $(TEST_FLAGS)
test-ui: generate boot
	$(XCB) test -project PokePoke.xcodeproj -scheme PokePoke-Dev $(TEST_FLAGS)
test: test-unit test-ui
check-prod-clean: build
	$(XCB) build -project PokePoke.xcodeproj -scheme PokePoke-Prod -configuration "Prod Release" -destination 'generic/platform=iOS Simulator'
	scripts/check-prod-clean.sh
check: lint build check-prod-clean test
	@echo "make check: OK (simulator: $(SIM))"
# Kiểm nhanh cho từng task: chỉ bản Dev. Khi nào phải chạy `check` đầy đủ: CLAUDE.md, "Quy trình mỗi task".
check-fast: lint test
	@echo "make check-fast: OK (simulator: $(SIM))"
clean:
	rm -rf build
