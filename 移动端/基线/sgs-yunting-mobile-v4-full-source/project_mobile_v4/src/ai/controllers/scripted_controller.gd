extends RefCounted
var payloads : Array = [ ]
var cursor : int = 0
func choose ( _observation : Dictionary , _request : Dictionary ) -> Dictionary :
	if cursor >= payloads . size ( ) : return { 'ok' : true , 'waiting' : true }
	var payload : Dictionary = payloads [ cursor ] . duplicate ( true )
	cursor += 1
	return { 'ok' : true , 'payload' : payload }
func snapshot ( ) -> Dictionary :
	return { 'type' : 'scripted' , 'payloads' : payloads . duplicate ( true ) , 'cursor' : cursor }
func restore ( data : Dictionary ) -> bool :
	if not data . get ( 'payloads' ) is Array or not data . get ( 'cursor' ) is int : return false
	for payload in data . payloads :
		if not payload is Dictionary : return false
	if data . cursor < 0 or data . cursor > data . payloads . size ( ) : return false
	payloads = data . payloads . duplicate ( true )
	cursor = data . cursor
	return true
