class_name LobbyService
extends RefCounted

## Co-op room-code encoder/decoder & GodotSteam P2P readiness adapter.


static func is_steam_available() -> bool:
	return Engine.has_singleton("Steam")


static func encode_room_code(ip: String, port: int) -> String:
	var parts: PackedStringArray = ip.strip_edges().split(".")
	if parts.size() != 4:
		return ""
	var oct_hex: String = ""
	for p in parts:
		if not p.is_valid_int():
			return ""
		var v: int = int(p)
		if v < 0 or v > 255:
			return ""
		oct_hex += "%02X" % v
	var cl_port: int = clampi(port, 1, 65535)
	return "NEO-%s-%04X" % [oct_hex, cl_port]


static func decode_room_code(code: String) -> Dictionary:
	var clean: String = code.strip_edges().to_upper()
	var segs: PackedStringArray = clean.split("-")
	if segs.size() != 3 or segs[0] != "NEO" or segs[1].length() != 8 or segs[2].length() != 4:
		return {"ok": false, "ip": "", "port": NetSession.DEFAULT_PORT}
	var ip_parts: Array[String] = []
	for i in range(4):
		var hx: String = segs[1].substr(i * 2, 2)
		if not hx.is_valid_hex_number():
			return {"ok": false, "ip": "", "port": NetSession.DEFAULT_PORT}
		ip_parts.append(str(hx.hex_to_int()))
	if not segs[2].is_valid_hex_number():
		return {"ok": false, "ip": "", "port": NetSession.DEFAULT_PORT}
	var port: int = segs[2].hex_to_int()
	if port < 1 or port > 65535:
		return {"ok": false, "ip": "", "port": NetSession.DEFAULT_PORT}
	return {"ok": true, "ip": ".".join(ip_parts), "port": port}
