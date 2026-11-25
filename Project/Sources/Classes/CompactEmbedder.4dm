// Embedder for 4D Embedding Studio that asks the model for compact vectors (fewer dimensions).
// Embedding Studio's built-in embedder calls embeddings.create(input; model) without parameters, so it
// always gets the model's full size (1,536 for text-embedding-3-small). Same interface: embed(), embedBatch().
property dimensions : Integer
property maxRetries : Integer
property client : cs.AIKit.OpenAI

Class constructor($options : Object)
	This.dimensions:=Num($options.dimensions)
	This.maxRetries:=($options.maxRetries=Null) ? 3 : Num($options.maxRetries)
	This.client:=cs.AIKit.OpenAI.new()

Function embed($text : Text; $model : Text) : cs.EmbeddingStudio.EmbedderResult
	return cs.EmbeddingStudio.EmbedderResult.new(This._create($text; $model); False)

Function embedBatch($texts : Collection; $model : Text) : cs.EmbeddingStudio.EmbedderResult
	If ($texts=Null) || ($texts.length=0)
		return cs.EmbeddingStudio.EmbedderResult.new()
	End if
	return cs.EmbeddingStudio.EmbedderResult.new(This._create($texts; $model); True)

// One API call, retried after a pause when it fails (rate limits are the usual cause)
Function _create($input : Variant; $model : Text) : cs.AIKit.OpenAIEmbeddingsResult
	var $parameters : cs.AIKit.OpenAIEmbeddingsParameters:=cs.AIKit.OpenAIEmbeddingsParameters.new({dimensions: This.dimensions})
	var $result : cs.AIKit.OpenAIEmbeddingsResult
	var $attempt : Integer
	For ($attempt; 0; This.maxRetries)
		$result:=This.client.embeddings.create($input; $model; $parameters)
		If ($result.success)
			return $result
		End if
		DELAY PROCESS(Current process; 60*(2^$attempt))
	End for
	throw({componentSignature: "AISL"; message: "Embedding failed after retries"; errors: $result.errors})
