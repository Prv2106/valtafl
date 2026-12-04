GODOT ?= godot
PROJECT := game
BUILD := build

.PHONY: check test run export-mac export-win clean

# Parse every script and import assets headless; fails on script errors.
check:
	$(GODOT) --headless --path $(PROJECT) --import --quit

test:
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
