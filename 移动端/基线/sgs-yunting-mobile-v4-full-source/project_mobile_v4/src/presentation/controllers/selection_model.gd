extends RefCounted
const DecisionCodec = preload ( 'res://src/presentation/controllers/decision_codec.gd' )
var request : Dictionary = { }
var draft : Dictionary = { }
var status : String = 'IDLE'
func bind ( value : Dictionary ) -> void :
	request = value . duplicate ( true )
	draft . clear ( )
	status = 'EDITING' if request . get ( 'candidates_visible' , false ) else 'IDLE'
func edit ( payload : Dictionary ) -> void :
	if status == 'EDITING' : draft = payload . duplicate ( true )
func preview ( session : RefCounted ) -> Dictionary :
	if status != 'EDITING' : return { 'ok' : false , 'code' : 'NOT_EDITING' }
	return session . preview_decision ( str ( request . get ( 'request_id' , '' ) ) , DecisionCodec . encode ( request , draft ) )
func expire ( ) -> void :
	request . clear ( )
	draft . clear ( )
	status = 'EXPIRED'
func complete ( accepted : bool ) -> void :
	status = 'ACCEPTED' if accepted else 'EDITING'
func begin_submit ( ) -> Dictionary :
	if status != 'EDITING' : return { 'ok' : false , 'code' : 'NOT_EDITING' }
	status = 'SUBMITTING'
	return { 'ok' : true , 'input' : DecisionCodec . encode ( request , draft ) }
