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

export-mac:
	mkdir -p $(BUILD)/mac
	$(GODOT) --headless --path $(PROJECT) --export-release "macOS" ../$(BUILD)/mac/Valtafl.zip

export-win:
	mkdir -p $(BUILD)/win
	$(GODOT) --headless --path $(PROJECT) --export-release "Windows Desktop" ../$(BUILD)/win/Valtafl.exe

clean:
	rm -rf $(BUILD) $(PROJECT)/.godot
