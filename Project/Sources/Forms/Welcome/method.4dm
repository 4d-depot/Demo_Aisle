// What the window shows, read from 4D when it opens
If (FORM Event.code=On Load)
	Form.catalog:=cs.Format.me.count(ds.Product.all().length)+" products"
	Form.index:=ds.Product.hasVectorIndex() ? "Ready" : "Not built yet"
	Form.aiKey:=cs.Embeddings.me.keyIsSet() ? "Set" : "Missing"
	Form.appURL:="http://localhost:"+String(WEB Server.HTTPPort)+"/$lib/renderer/?w=Aisle"
	Form.studioURL:="http://localhost:7080/studio/"  // Qodly Studio is served by 4D's WebAdmin server (default port 7080), not by the app's port
	Form.address:="Qodly Studio asks for the WebAdmin access key; Design > Qodly Studio… in 4D opens it directly."
	OBJECT SET VISIBLE(*; "keyHelp"; Form.aiKey="Missing")
End if
