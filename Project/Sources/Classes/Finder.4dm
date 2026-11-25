// Searches the catalog by meaning with the vector index ("indexed") or as a full scan ("unindexed"),
// or both on the same vector ("compare"), and keeps the last times of each method in memory for the page.
// Similarity levels per feature were calibrated on the catalog and the demo supplier files.
property levels : Object
property topCount : Integer

singleton Class constructor()
	This.levels:={search: 0.45; similar: 0.75; supplierMatch: 0.85; duplicate: 0.97}
	This.topCount:=24

// Products that mean what the words say. The words are embedded once, then served from QueryVector.
Function searchText($text : Text; $criteria : Object; $method : Text) : Object
	var $query : Object:=ds.QueryVector.vectorOf($text)
	var $result : Object:=This.run("search"; $query.vector; This.levels.search; cs.ProductFilter.new($criteria); $method; Null)
	$result.embedding:={ms: $query.ms; cached: $query.cached}
	return $result

// Products that read like $product (substitutes), without the product itself
Function similarTo($product : cs.ProductEntity; $criteria : Object; $method : Text) : Object
	return This.run("similar"; $product.embedding; This.levels.similar; cs.ProductFilter.new($criteria); $method; $product)

// One search, or both ways when $method is "compare"; the products shown come from the indexed run
Function run($action : Text; $vector : 4D.Vector; $level : Real; $filter : cs.ProductFilter; $method : Text; $exclude : cs.ProductEntity) : Object
	var $context : Object:={action: $action; level: $level; filters: $filter.summary; \
		catalogSize: ds.Product.all().length; candidates: $filter.candidates(); pairID: Generate UUID}
	var $result : Object:=OB Copy($context)
	If ($method="compare")
		var $unindexed : Object:=This._find("unindexed"; $vector; $level; $filter; $exclude)
		var $indexed : Object:=This._find("indexed"; $vector; $level; $filter; $exclude)
		var $inCommon : Real:=($unindexed.top.length=0) ? 100 : Round($indexed.top.and($unindexed.top).length/$unindexed.top.length*100; 1)
		$result.unindexed:=This._timed($unindexed)
		$result.indexed:=This._timed($indexed)
		$result.topInCommon:=$inCommon
		$result.speedup:=($indexed.ms=0) ? Null : Round($unindexed.ms/$indexed.ms; 1)
		$result.products:=This.rows($indexed.top; $vector)
	Else
		var $run : Object:=This._find($method; $vector; $level; $filter; $exclude)
		$result[$method]:=This._timed($run)
		$result.products:=This.rows($run.top; $vector)
	End if
	return $result

// The single closest product above $level, timed; used by the duplicate check and supplier matching
Function closest($vector : 4D.Vector; $level : Real; $method : Text; $exclude : cs.ProductEntity) : Object
	var $run : Object:=This._find($method; $vector; $level; cs.ProductFilter.new(Null); $exclude)
	var $product : cs.ProductEntity:=$run.top.first()
	return {product: $product; similarity: ($product=Null) ? 0 : $product.embedding.cosineSimilarity($vector); ms: $run.ms}

// The time of one run as the page shows it. The first run of a method since 4D started reads from disk:
// it is marked cold and kept out of the trend. Warm times are kept in memory, the last twelve per method.
Function _timed($run : Object) : Object
	var $cold : Boolean
	Use (Storage)
		If (Storage.recentRuns=Null)
			Storage.recentRuns:=New shared object
		End if
		Use (Storage.recentRuns)
			$cold:=(Storage.recentRuns[$run.method]=Null)
			If ($cold)
				Storage.recentRuns[$run.method]:=New shared collection
			Else
				Storage.recentRuns[$run.method].push($run.ms)
				If (Storage.recentRuns[$run.method].length>12)
					Storage.recentRuns[$run.method].remove(0)
				End if
			End if
		End use
	End use
	return {ms: $run.ms; results: $run.results; cold: $cold}

// The last twelve warm times of each method, oldest first: the sparklines in the speed tiles
Function trend() : Collection
	var $runs : Object:=Storage.recentRuns
	var $indexed : Collection:=(($runs=Null) || ($runs.indexed=Null)) ? [] : $runs.indexed.copy()
	var $unindexed : Collection:=(($runs=Null) || ($runs.unindexed=Null)) ? [] : $runs.unindexed.copy()
	var $rows : Collection:=[]
	var $position : Integer
	For ($position; 0; 11)
		$rows.push({x: String($position+1); \
			indexed: ($position<$indexed.length) ? $indexed[$position] : Null; \
			unindexed: ($position<$unindexed.length) ? $unindexed[$position] : Null})
	End for
	return $rows

// The measured query: only the field differs between the two methods
Function _find($method : Text; $vector : 4D.Vector; $level : Real; $filter : cs.ProductFilter; $exclude : cs.ProductEntity) : Object
	var $field : Text:=($method="indexed") ? "embedding" : "embeddingUnindexed"
	var $parameters : Object:=OB Copy($filter.parameters)
	$parameters.vector:={vector: $vector; metric: mk cosine; threshold: $level}
	var $criteria : Text:=($filter.where="") ? "" : (" and "+$filter.where)
	If ($exclude#Null)  // inside the query, so the similarity order is kept
		$criteria+=" and ID # :exclude"
		$parameters.exclude:=$exclude.ID
	End if
	var $t0 : Integer:=Milliseconds
	var $found : cs.ProductSelection:=ds.Product.query($field+" > :vector"+$criteria+" order by "+$field+" desc"; {parameters: $parameters})
	var $ms : Integer:=Milliseconds-$t0
	return {method: $method; ms: $ms; results: $found.length; top: $found.slice(0; This.topCount)}

// What a result card shows, with the similarity to $vector as a percentage (none when browsing without a vector)
Function rows($products : cs.ProductSelection; $vector : 4D.Vector) : Collection
	var $format : cs.Format:=cs.Format.me
	var $rows : Collection:=[]
	var $product : cs.ProductEntity
	For each ($product; $products)
		$rows.push({ID: $product.ID; name: $product.name; brand: $product.brand; imageUrl: $product.imageUrl; \
			nutriBadge: $format.nutriBadge($product.nutriScore); \
			badge: $format.dietBadge($product.labels); stores: String($product.storeCount)+" stores"; storeCount: $product.storeCount; \
			nutriRank: ($product.nutriScore="") ? 9 : Position(Uppercase($product.nutriScore); "ABCDE"); \
			match: ($vector=Null) ? Null : Round($product.embedding.cosineSimilarity($vector)*100; 0)})
	End for each
	return $rows
