class_name Online
extends Node
## The online server's client (server/app.js; docs/MULTIPLAYER.md): JSON
## over HTTP with Godot's HTTPRequest, which works in the exe, the apk and
## the web build (the server allows any origin).
##   var r := await net.api(HTTPClient.METHOD_POST, "/v1/runs", {"stamp": …})
##   r = {ok, status, data, error}: status 0 when the server can't be reached.

const TIMEOUT_SEC := 10.0

## The server's address, such as https://fod.example.com, or "" for none.
var base := ""
## Your secret token, from registering (POST /v1/players), or "".
var token := ""


func configured() -> bool:
	return base != ""


func api(method: int, path: String, body = null) -> Dictionary:
	if base == "":
		return {"ok": false, "status": 0, "data": {}, "error": "No server is set up."}
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SEC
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
