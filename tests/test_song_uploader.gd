extends Node
# Headless checks of the song upload server (SongUploader): it listens only while open, and a connection that sends
# nothing neither stops the game nor holds up another one (it froze the game for good, 2026-12-23).
# Run: godot --headless --path . res://tests/test_song_uploader.tscn

const PORT := 45801
const HOST := "127.0.0.1"
## frames an answer may take
const WAIT_FRAMES := 300

var failures := 0

func check(ok: bool, what: String) -> void:
	if ok:
		print("PASS: ", what)
	else:
		failures += 1
		printerr("FAIL: ", what)

## A connection to the server, or one that never connected (its status says which).
func open_connection() -> StreamPeerTCP:
	var peer := StreamPeerTCP.new()
	peer.connect_to_host(HOST, PORT)
	for i in WAIT_FRAMES:
		await get_tree().process_frame
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTING:
			break
	return peer

## Everything the server sends until it closes the connection.
func read_all(peer: StreamPeerTCP) -> String:
	var got := PackedByteArray()
	for i in WAIT_FRAMES:
		await get_tree().process_frame
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		if peer.get_available_bytes() > 0:
			got.append_array(peer.get_partial_data(peer.get_available_bytes())[1])
	return got.get_string_from_utf8()

func _ready() -> void:
	var uploader := SongUploader.new()
	uploader.PORT = PORT
	add_child(uploader)
	await get_tree().process_frame
	check(not uploader.is_open() and not uploader.is_processing(), "closed until the More tab opens it, and idle")
	check((await open_connection()).get_status() != StreamPeerTCP.STATUS_CONNECTED, "nobody can connect while it is closed")

	uploader.set_open(true)
	var silent := await open_connection()
	check(silent.get_status() == StreamPeerTCP.STATUS_CONNECTED, "open: a computer connects")
	var page := await open_connection()
	page.put_data("GET / HTTP/1.1\r\nHost: x\r\n\r\n".to_utf8_buffer())
	var answer: String = await read_all(page)
	check(answer.begins_with("HTTP/1.1 200 OK") and answer.strip_edges().ends_with("</html>"),
			"the page comes whole while another connection sends nothing")

	# a zip as a browser sends it, in two parts
	var body := PackedByteArray()
	body.append_array("--b\r\nContent-Disposition: form-data; name=\"file\"; filename=\"a.zip\"\r\n\r\n".to_utf8_buffer())
	body.append_array(PackedByteArray([0x50, 0x4B, 0x03, 0x04, 1, 2, 3, 4]))
	body.append_array("\r\n--b--\r\n".to_utf8_buffer())
	var saved := Constants.APPDATA_PATH + "Songs/Uploaded-%s.zip" % hash(body)
	DirAccess.make_dir_recursive_absolute(saved.get_base_dir())
	var upload := await open_connection()
	upload.put_data(("POST / HTTP/1.1\r\nContent-Type: multipart/form-data; boundary=b\r\nContent-Length: %d\r\n\r\n"
			% body.size()).to_utf8_buffer())
	upload.put_data(body.slice(0, 20))
	for i in 5:
		await get_tree().process_frame
	upload.put_data(body.slice(20))
	answer = await read_all(upload)
	check(answer.contains("uploaded successfully"), "a zip sent in two parts is taken")
	check(FileAccess.get_file_as_bytes(saved) == PackedByteArray([0x50, 0x4B, 0x03, 0x04, 1, 2, 3, 4]), "and saved whole")
	DirAccess.remove_absolute(saved)

	uploader._process(SongUploader.QUIET_SECONDS)
	check(uploader._connections.is_empty(), "the silent connection is dropped after %d s" % SongUploader.QUIET_SECONDS)
	await open_connection()
	uploader.set_open(false)
	check(not uploader.is_open() and uploader._connections.is_empty() and not uploader.is_processing(), "closing drops everyone and stops")
	uploader.set_open(true)
	check(uploader.is_open(), "it opens again")
	print("%d failure(s)" % failures)
	get_tree().quit(1 if failures else 0)
