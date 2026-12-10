class_name SettingsStore
extends RefCounted
## Player preferences, persisted in user://settings.cfg.

const PATH: String = "user://settings.cfg"

var highlights: bool = true
var flip: bool = true
var volume: float = 0.8 ## sound effects, 0..1
var music: float = 0.5 ## piano music, 0..1
var music_on: bool = true ## the quick mute in the lobby and the game bar


static func load_from(path: String = PATH) -> SettingsStore:
	var s: SettingsStore = SettingsStore.new()
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) != OK:
		return s
	s.highlights = cfg.get_value("board", "highlights", s.highlights) as bool
	s.flip = cfg.get_value("board", "flip", s.flip) as bool
	s.volume = clampf(cfg.get_value("audio", "volume", s.volume) as float, 0.0, 1.0)
	s.music = clampf(cfg.get_value("audio", "music", s.music) as float, 0.0, 1.0)
	s.music_on = cfg.get_value("audio", "music_on", s.music_on) as bool
	return s


func save(path: String = PATH) -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("board", "highlights", highlights)
	cfg.set_value("board", "flip", flip)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "music_on", music_on)
	return cfg.save(path) == OK
