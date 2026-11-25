// One model and one vector size for the whole app: the catalog and every search.
// Products were embedded once, in staging (StagedProduct); the catalog copies those vectors.
// Embedding Studio cannot load a class of this project by name, so the embedder object is handed to it.
property dimensions : Integer
property embedder : cs.CompactEmbedder

singleton Class constructor()
	This.dimensions:=512
	This.embedder:=cs.CompactEmbedder.new({dimensions: This.dimensions})

// The vector of a text typed in the app, made the same way as the product vectors
Function embed($text : Text) : 4D.Vector
	var $definition : Object:=cs.EmbeddingStudio.Settings.new().find("StagedProduct"; "embedding")
	return cs.EmbeddingStudio.StudioEmbedder.new(Null; {embedder: This.embedder}).embed($text; $definition).vector

// Whether the "embedding" model alias has a provider with an API key (Settings > AI, saved in AIProviders.json).
// Only checks that a key is there; the key itself is never read out.
Function keyIsSet() : Boolean
	var $file : 4D.File:=File("/SOURCES/AIProviders.json")
	If (Not($file.exists))
		return False
	End if
	var $settings : Object:=JSON Parse($file.getText())
	If ($settings.models=Null) || ($settings.models.embedding=Null) || ($settings.providers=Null)
		return False
	End if
	var $provider : Object:=$settings.providers[String($settings.models.embedding.provider)]
	return ($provider#Null) && (String($provider.apiKey)#"")
