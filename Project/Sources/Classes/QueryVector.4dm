Class extends DataClass

// The vector of typed words. Each distinct text is embedded once, then read from here,
// so repeated searches cost no API call and a demo can run offline.
Function vectorOf($text : Text) : Object
	var $key : Text:=Substring(Split string(Lowercase($text); " "; sk ignore empty strings+sk trim spaces).join(" "); 1; 300)
	var $cached : cs.QueryVectorEntity:=This.query("text === :1"; $key).first()
	If ($cached#Null)
		return {vector: $cached.embedding; ms: 0; cached: True}
	End if
	var $t0 : Integer:=Milliseconds
	var $entry : cs.QueryVectorEntity:=This.new()
	$entry.text:=$key
	$entry.embedding:=cs.Embeddings.me.embed($key)
	$entry.createdAt:=String(Timestamp)
	$entry.save()
	return {vector: $entry.embedding; ms: Milliseconds-$t0; cached: False}
