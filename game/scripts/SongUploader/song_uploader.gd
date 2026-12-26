extends Node
class_name SongUploader

# allows the player to upload a zip song file into the game songs folder, good for quest or web users

var server := TCPServer.new()
@export var PORT := 45800
static var UPLOAD_DIR := Constants.APPDATA_PATH+"temp/"
const CRLF := "\r\n"
const CRLFCRLF := "\r\n\r\n"
const GET := "GET "

## A connection that neither sends nor takes anything for this long is dropped (browsers open spare ones they never use).
const QUIET_SECONDS := 10.0
## Headers longer than this are refused: a browser's are about 1 KB.
const MAX_HEADER_BYTES := 16384

## One browser connection: what came in so far, then the answer going out.
class Connection:
	var peer: StreamPeerTCP
	var request := PackedByteArray()
	var headers := ""
	## where the body starts in `request`, and its length; 0 until the headers are in
	var body_start := 0
	var body_length := 0
	var reply := PackedByteArray()
	var sent := 0
	var quiet := 0.0

var _connections: Array[Connection] = []

signal changed(name: StringName)

# reference to the main main node (used for playing downloadable song previews)
@export var main_menu_ref: MainMenu

func _enter_tree() -> void:
	if not DirAccess.dir_exists_absolute(UPLOAD_DIR):
		DirAccess.make_dir_recursive_absolute(UPLOAD_DIR)

func _ready() -> void:
	set_process(server.is_listening())

## Opens the server, or closes it and drops its connections: it runs only while the menu shows its address
## (MainMenu.update_uploader), never during a song.
func set_open(open: bool) -> void:
	if open == server.is_listening():
		return
	if open:
		var err := server.listen(PORT)
		if err != OK:
			print("Failed to start server: ", err)
	else:
		server.stop()
		for connection in _connections:
			connection.peer.disconnect_from_host()
		_connections.clear()
	set_process(server.is_listening())

func is_open() -> bool:
	return server.is_listening()

func get_server_url() -> String:
	var ips := IP.get_local_addresses()
	var v4ips := []
	for i in range(ips.size()):
		if ips[i].count(".") == 3 and ips[i] != "127.0.0.1":
			v4ips.append(ips[i])
	if not v4ips.is_empty():
		return "http://%s:%s"%[v4ips[v4ips.size()-1], PORT]
	return "http://localhost:%s"%[ PORT]

func _process(delta: float) -> void:
	while server.is_connection_available():
		var connection := Connection.new()
		connection.peer = server.take_connection()
		_connections.append(connection)
	for i in range(_connections.size() - 1, -1, -1):
		if not _serve(_connections[i], delta):
			_connections[i].peer.disconnect_from_host()
			_connections.remove_at(i)

## Takes what has arrived on the connection, or sends the next part of its answer, without ever waiting for the other
## side (a silent one used to freeze the game). False once it is done, closed or quiet for QUIET_SECONDS.
func _serve(connection: Connection, delta: float) -> bool:
	var peer := connection.peer
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	var moved := 0
	if connection.reply.is_empty():
		moved = peer.get_available_bytes()
		if moved > 0:
			connection.request.append_array(peer.get_partial_data(moved)[1])
			connection.reply = _answer(connection)
	else:
		moved = peer.put_partial_data(connection.reply.slice(connection.sent))[1]
		connection.sent += moved
		if connection.sent == connection.reply.size():
			return false
	connection.quiet = 0.0 if moved > 0 else connection.quiet + delta
	return connection.quiet < QUIET_SECONDS

## The answer to the connection's request, saving the file it brought; empty while part of the request is missing.
func _answer(connection: Connection) -> PackedByteArray:
	if connection.body_start == 0:
		var headers_end := find_byte_pattern(connection.request, CRLFCRLF.to_utf8_buffer())
		if headers_end == -1:
			return make_error_response("400 Bad Request") if connection.request.size() > MAX_HEADER_BYTES else PackedByteArray()
		connection.body_start = headers_end + CRLFCRLF.length()
		connection.headers = connection.request.slice(0, connection.body_start).get_string_from_utf8()
		if connection.headers.begins_with(GET):
			return make_get_response(connection.headers)
		if not connection.headers.begins_with("POST "):
			return make_error_response("405 Method Not Allowed")
		const LENGTH_HEADER := "Content-Length: "
		var length_at := connection.headers.find(LENGTH_HEADER)
		if length_at == -1:
			return make_error_response("400 Bad Request")
		connection.body_length = int(connection.headers.substr(length_at + LENGTH_HEADER.length()).split(CRLF)[0])
	if connection.request.size() - connection.body_start < connection.body_length:
		return PackedByteArray()
	var reply := handle_post(connection.headers, connection.request.slice(connection.body_start), connection.body_length)
	if main_menu_ref:
		main_menu_ref._on_LoadPlaylists_Button_pressed()
	return reply

static func make_get_response(headers: String) -> PackedByteArray:
	var path := StringName(headers.substr(GET.length(), headers.find(" ", GET.length()) - GET.length()))
	match path:
		&"/Roboto-Medium.ttf":
			return make_response_from_file("res://OQ_Toolkit/OQ_UI2D/theme/Roboto-Medium.ttf", "font/ttf")
		&"/favicon.ico":
			return make_response_from_file("res://game/data/beepsaber_logo.png", "image/png")
		&"/style.css":
			return make_response_from_file("res://game/scripts/SongUploader/style.css", "text/css")
		_:
			return make_response_from_file("res://game/scripts/SongUploader/prompt.html", "text/html")

static func make_response_from_file(path: String, type: String) -> PackedByteArray:
	var file := FileAccess.get_file_as_bytes(path)
	
	var headers := (
		"HTTP/1.1 200 OK" + CRLF +
		"Content-Type: %s" + CRLF +
		"Content-Length: %d" + CRLF +
		"Connection: close" + CRLFCRLF
	) % [type, file.size()]
	
	return headers.to_utf8_buffer() + file

static func find_byte_pattern(data: PackedByteArray, pattern: PackedByteArray, start: int = 0) -> int:
	if pattern.size() > data.size():
		return -1
	
	for i in range(start, data.size() - pattern.size() + 1):
		var found := true
		for j in range(pattern.size()):
			if data[i + j] != pattern[j]:
				found = false
				break
		if found:
			return i
	return -1
	
static func is_zip(file: PackedByteArray) -> bool:
	if file.size() < 5:
		return false
	return file[0] == 0x50 and file[1] == 0x4B and file[2] == 0x03 and file[3] == 0x04

static func is_jpg(file: PackedByteArray) -> bool:
	if file.size() < 4:
		return false
	return file[0] == 0xFF and file[1] == 0xD8 and file[2] == 0xFF
	
static func is_png(file: PackedByteArray) -> bool:
	if file.size() < 9:
		return false
	return file[0] == 0x89 and file[1] == 0x50 and file[2] == 0x4E and file[3] == 0x47 and file[4] == 0x0D and file[5] == 0x0a and file[6] == 0x1a and file[7] == 0x0a

func handle_post(post_headers: String, post_body: PackedByteArray, content_length: int) -> PackedByteArray:
	# Find the boundary in the Content-Type header
	const BOUNDARY_HEADER := "Content-Type: multipart/form-data; boundary="
	var boundary_match := post_headers.find(BOUNDARY_HEADER)
	if boundary_match == -1:
		return make_error_response("400 Bad Request")
	
	var boundary_delimiter := post_headers.substr(boundary_match + BOUNDARY_HEADER.length()).split(CRLF)[0]
	
	# Find the file content boundaries
	var zipfile_start := find_byte_pattern(post_body, CRLFCRLF.to_utf8_buffer(), boundary_delimiter.length())
	if zipfile_start == -1:
		return make_error_response("400 Bad Request")
	zipfile_start += CRLFCRLF.length()
	
	# Find the end boundary
	var boundary_end := "--" + boundary_delimiter + "--"
	var length_to_look_back := (CRLF + boundary_end + CRLF).length()
	var zipfile_end := find_byte_pattern(post_body, boundary_end.to_utf8_buffer(), content_length - length_to_look_back)
	if zipfile_end == -1:
		return make_error_response("400 Bad Request")
	zipfile_end -= CRLF.length()
	
	# Extract and save the file content
	var filename := "Uploaded-%s"%[hash(post_body)]
	var file_content := post_body.slice(zipfile_start, zipfile_end)
	var file : FileAccess
	var ext : String
	if is_zip(file_content):
		file = FileAccess.open(Constants.APPDATA_PATH + "Songs/" + filename + ".zip", FileAccess.WRITE)
		ext = ".zip"
	elif is_jpg(file_content):
		file = FileAccess.open(Constants.APPDATA_PATH + "Backgrounds/" + filename + ".jpg", FileAccess.WRITE)
		ext = ".jpg"
	elif is_png(file_content):
		file = FileAccess.open(Constants.APPDATA_PATH + "Backgrounds/" + filename + ".png", FileAccess.WRITE)
		ext = ".png"
	else:
		return make_error_response("Not a zip, jpeg or png")
	file.store_buffer(file_content)
	file.close()
	if ext != ".zip":
		changed.emit("background_uploaded")
	
#	var unzipped_dir := unzip_song(filename)
#	if unzipped_dir.is_empty() or DirAccess.get_files_at(unzipped_dir).is_empty():
#		return make_error_response("400 Unable to unzip file")
	
	# Send success response
	var response_body := """<!DOCTYPE html>
<html>
<head>
	<title>Upload Success</title>
	<link rel="stylesheet" href="/style.css" />
</head>
<body>
	<h2>File uploaded successfully!</h2>
	<h4>%s</h4>
	<p>File Name: %s</p>
	<p>Size: %d bytes</p>
	<p><a href="/">Upload another file</a></p>
</body>
</html>""" % [
	"The song should appear in your list now" if ext==".zip" else 
	"You can select the background in the Settings",
	filename+ext, file_content.size()]

	var response_headers := (
		"HTTP/1.1 200 OK" + CRLF +
		"Content-Type: text/html" + CRLF +
		"Content-Length: %d" + CRLF +
		"Connection: close" + CRLFCRLF
	) % response_body.length()
	
	return (response_headers + response_body).to_utf8_buffer()

static func make_error_response(error: String) -> PackedByteArray:
	var body := """<!DOCTYPE html>
<html>
<head>
	<title>Error</title>
	<link rel="stylesheet" href="/style.css" />
</head>
<body>
	<h2>Error: %s</h2>
	<p><a href="/">Go back</a></p>
</body>
</html>""" % error
	
	var headers := (
		"HTTP/1.1 %s" + CRLF +
		"Content-Type: text/html" + CRLF +
		"Content-Length: %d" + CRLF +
		"Connection: close" + CRLFCRLF
	) % [error, body.length()]
	
	return (headers + body).to_utf8_buffer()

func _exit_tree() -> void:
	server.stop()

static func unzip_song(filename := "") -> String:
	var zippath := UPLOAD_DIR + filename + ".zip"
	var song_out_dir := Constants.APPDATA_PATH + ("Songs/%s/"%filename)
	
	if DirAccess.make_dir_recursive_absolute(song_out_dir) != OK: 
		vr.log_error(
			"unzip_song - " +
			"Failed to create song output dir '%s'" % song_out_dir)
		return ""
	
	Utils.unzip(zippath,song_out_dir)
	
	DirAccess.remove_absolute(zippath)
	
	return song_out_dir
