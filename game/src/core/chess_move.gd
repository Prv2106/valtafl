class_name ChessMove
extends RefCounted
## A chess move as plain data. Compare with equals(), not ==.

const QUIET: int = 0
const CAPTURE: int = 1
const DOUBLE_PUSH: int = 2
const EN_PASSANT: int = 4
const CASTLE: int = 8

const _FILES: String = "abcdefgh"
const _RANKS: String = "12345678"
const _PROMO_CHARS: String = ".pnbrqk"

var from_sq: int
var to_sq: int
var promotion: int ## Piece type (ChessPosition.KNIGHT..QUEEN) or 0.
var flags: int


func _init(from: int = 0, to: int = 0, promo: int = 0, move_flags: int = QUIET) -> void:
	from_sq = from
	to_sq = to
	promotion = promo
	flags = move_flags


func is_capture() -> bool:
	return (flags & CAPTURE) != 0


func equals(other: ChessMove) -> bool:
	return other != null and from_sq == other.from_sq and to_sq == other.to_sq and promotion == other.promotion


func to_uci() -> String:
	var uci: String = square_name(from_sq) + square_name(to_sq)
	if promotion != 0:
		uci += _PROMO_CHARS[promotion]
	return uci


static func square_name(sq: int) -> String:
	return _FILES[sq & 7] + _RANKS[sq >> 3]


## Returns 0..63, or -1 if `name` is not a square like "e4".
static func parse_square(name: String) -> int:
	if name.length() != 2:
		return -1
	var file: int = _FILES.find(name[0])
	var rank: int = _RANKS.find(name[1])
	if file < 0 or rank < 0:
		return -1
	return rank * 8 + file
