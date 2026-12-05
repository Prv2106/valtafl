class_name SettingsStore
extends RefCounted
## Player preferences, persisted in user://settings.cfg.

const PATH: String = "user://settings.cfg"

var highlights: bool = true
var flip: bool = true
var opponent: int = -1 ## -1 = human (Pass & Play), else a StockfishEngine.Difficulty
var human_color: int = ChessPosition.WHITE ## the side the human plays against the engine
var volume: float = 0.8 ## 0..1


static func load_from(path: String = PATH) -> SettingsStore:
	var s: SettingsStore = SettingsStore.new()
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) != OK:
		return s
	s.highlights = cfg.get_value("board", "highlights", s.highlights) as bool
	s.flip = cfg.get_value("board", "flip", s.flip) as bool
	s.opponent = clampi(cfg.get_value("game", "opponent", s.opponent) as int, -1, StockfishEngine.Difficulty.HARD)
	var color: int = cfg.get_value("game", "human_color", s.human_color) as int
	s.human_color = color if color == ChessPosition.BLACK else ChessPosition.WHITE
	s.volume = clampf(cfg.get_value("audio", "volume", s.volume) as float, 0.0, 1.0)
	return s


func save(path: String = PATH) -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("board", "highlights", highlights)
	cfg.set_value("board", "flip", flip)
	cfg.set_value("game", "opponent", opponent)
	cfg.set_value("game", "human_color", human_color)
	cfg.set_value("audio", "volume", volume)
	return cfg.save(path) == OK
