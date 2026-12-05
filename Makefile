GODOT ?= godot
PROJECT := game
BUILD := build

.PHONY: import check test run export-mac export-win clean

import:
	$(GODOT) --headless --path $(PROJECT) --import --quit

# Parse every project script headless. Godot's --check-only exits 0 even on
# parse errors, so fail on any ERROR/WARNING line in its output instead.
check: import
	@cd $(PROJECT) && fail=0; for f in $$(find src tests -name '*.gd'); do \
		out=$$($(GODOT) --headless --path . --check-only --script "res://$$f" 2>&1 | grep -E "ERROR|WARNING"); \
		if [ -n "$$out" ]; then echo "FAIL $$f"; echo "$$out"; fail=1; fi; \
	done; [ $$fail -eq 0 ] && echo "check: all scripts parse cleanly"

test: import
	$(GODOT) --headless --path $(PROJECT) -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit

run:
	$(GODOT) --path $(PROJECT)

# Each build bundles its Stockfish binary beside the game executable (StockfishEngine.default_path).
# The .app is assembled and ad-hoc signed in MAC_STAGE, outside iCloud Drive (iCloud tags files
# with metadata codesign rejects), then zipped into build/mac.
MAC_STAGE := /tmp/valtafl-mac-export
export-mac: import
	rm -rf $(BUILD)/mac $(MAC_STAGE) && mkdir -p $(BUILD)/mac $(MAC_STAGE)
	$(GODOT) --headless --path $(PROJECT) --export-release "macOS" $(MAC_STAGE)/Valtafl.app
	cp bin/macos/stockfish $(MAC_STAGE)/Valtafl.app/Contents/MacOS/
	cp bin/macos/Copying.txt $(MAC_STAGE)/Valtafl.app/Contents/Resources/Stockfish-Copying.txt
	xattr -cr $(MAC_STAGE)/Valtafl.app
	codesign --force --deep --sign - $(MAC_STAGE)/Valtafl.app
	ditto -c -k --keepParent $(MAC_STAGE)/Valtafl.app $(BUILD)/mac/Valtafl-macos.zip

export-win: import
	rm -rf $(BUILD)/win && mkdir -p $(BUILD)/win
	$(GODOT) --headless --path $(PROJECT) --export-release "Windows Desktop" ../$(BUILD)/win/Valtafl.exe
	cp bin/windows/stockfish.exe bin/windows/Copying.txt $(BUILD)/win/

clean:
	rm -rf $(BUILD) $(PROJECT)/.godot
