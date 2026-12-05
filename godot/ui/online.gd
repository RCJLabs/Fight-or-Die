class_name Online
extends Node
## The online server's client (server/app.js; docs/MULTIPLAYER.md): JSON
## over HTTP with Godot's HTTPRequest, which works in the exe, the apk and
## the web build (the server allows any origin).
##   var r := await net.api(HTTPClient.METHOD_POST, "/v1/runs", {"stamp": …})
##   r = {ok, status, data, error}: status 0 when the server can't be reached.

const TIMEOUT_SEC := 10.0
## Extra certificates this one device trusts, in PEM: for antivirus that
## re-signs HTTPS (Norton's SSL/TLS scanning), whose root Godot's own
## certificate bundle doesn't have. When the file is there it replaces the
## bundle, so it should also hold the server's real root (docs/MULTIPLAYER.md).
const TRUSTED_CERTS := "user://trusted_certs.crt"

## The server's address, such as https://fod.example.com, or "" for none.
var base := ""
## Your secret token, from registering (POST /v1/players), or "".
var token := ""


var _tls_checked := false
var _tls: TLSOptions = null


func _tls_options() -> TLSOptions:
	if not _tls_checked:
		_tls_checked = true
		if FileAccess.file_exists(TRUSTED_CERTS):
			var cert := X509Certificate.new()
			if cert.load(TRUSTED_CERTS) == OK:
				_tls = TLSOptions.client(cert)
	return _tls


func configured() -> bool:
	return base != ""


func api(method: int, path: String, body = null) -> Dictionary:
	if base == "":
		return {"ok": false, "status": 0, "data": {}, "error": "No server is set up."}
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SEC
	if base.begins_with("https://") and _tls_options() != null:
		http.set_tls_options(_tls_options())
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if token != "":
		headers.append("Authorization: Bearer " + token)
	var err := http.request(base + path, headers, method, JSON.stringify(body) if body != null else "")
	if err != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "data": {}, "error": "Couldn't reach the server."}
	var res: Array = await http.request_completed
	http.queue_free()
	var result: int = res[0]
	var status: int = res[1]
	if result != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": 0, "data": {}, "error": "Couldn't reach the server."}
	var data = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if not (data is Dictionary):
		data = {}
	var ok := status >= 200 and status < 300
	return {"ok": ok, "status": status, "data": data, "error": "" if ok else str(data.get("error", "The server said no (%d)." % status))}
