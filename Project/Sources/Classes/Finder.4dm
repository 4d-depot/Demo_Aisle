// Searches the catalog by meaning with the vector index ("indexed") or as a full scan ("unindexed"),
// or both on the same vector ("compare"), and keeps the last times of each method in memory for the page.
// Similarity levels per feature were calibrated on the catalog and the demo supplier files.
property levels : Object
property topCount : Integer

singleton Class constructor()
	This.levels:={search: 0.45; strictSearch: 0.97; similar: 0.75; supplierMatch: 0.85; duplicate: 0.97}
	This.topCount:=24

// Products that mean what the words say. The words are embedded once, then served from QueryVector.
// $threshold: "strict" keeps only near-identical matches (the duplicate level); anything else is the normal search level.
Function searchText($text : Text; $criteria : Object; $method : Text; $threshold : Text) : Object
	var $query : Object:=ds.QueryVector.vectorOf($text)
	var $level : Real:=($threshold="strict") ? This.levels.strictSearch : This.levels.search
	var $result : Object:=This.run("search"; $query.vector; $level; cs.ProductFilter.new($criteria); $method; Null)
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
	Case of
		: ($method="compare") && ($action#"search")  // substitutes: both ways, one after the other, in one answer
			var $unindexed : Object:=This._find("unindexed"; $vector; $level; $filter; $exclude)
			var $both : Object:=This._find("indexed"; $vector; $level; $filter; $exclude)
			$result.unindexed:=This._timed($unindexed)
			$result.indexed:=This._timed($both)
			$result.topInCommon:=($unindexed.top.length=0) ? 100 : Round($both.top.and($unindexed.top).length/$unindexed.top.length*100; 1)
			$result.speedup:=($both.ms=0) ? Null : Round($unindexed.ms/$both.ms; 1)
			$result.products:=This.rows($both.top; $vector)
		: ($method="compare")
			// Search: the indexed search runs first, then the full scan starts in a worker, so each one is timed
			// alone. The page shows the indexed answer right away, then asks Product.finishScan for the scan time.
			This._openScan($context.pairID)
			var $indexed : Object:=This._find("indexed"; $vector; $level; $filter; $exclude)
			$result.indexed:=This._timed($indexed)
			This._keepIndexed($context.pairID; $indexed; $result.indexed.cold)
			$result.pending:=True
			$result.products:=This.rows($indexed.top; $vector)
			This._startScan($context.pairID; $vector; $level; $filter; $exclude)  // last, so the answer is ready first
		Else
			var $run : Object:=This._find($method; $vector; $level; $filter; $exclude)
			$result[$method]:=This._timed($run)
			$result.products:=This.rows($run.top; $vector)
	End case
	return $result

// ---------- the full scan of a comparison, started in a worker once the indexed search has answered ----------
// Storage.scans holds the latest comparison only: {latest: pairID; <pairID>: {done; ms; results; top; indexedMs; indexedTop; indexedCold}}

Function _openScan($pair : Text)
	Use (Storage)
		Storage.scans:=New shared object("latest"; $pair)  // a newer search replaces the older one
	End use
	Use (Storage.scans)
		Storage.scans[$pair]:=New shared object("done"; False)
	End use

Function _startScan($pair : Text; $vector : 4D.Vector; $level : Real; $filter : cs.ProductFilter; $exclude : cs.ProductEntity)
	CALL WORKER("Aisle full scan"; Formula(cs.Finder.me._scanInWorker($1; $2; $3; $4; $5; $6)); \
		$pair; $vector.toCollection(); $level; $filter.where; $filter.parameters; ($exclude=Null) ? 0 : $exclude.ID)

// Runs in the "Aisle full scan" worker; skipped when a newer search replaced this one before it started
Function _scanInWorker($pair : Text; $values : Collection; $level : Real; $where : Text; $parameters : Object; $excludeID : Integer)
	If (Storage.scans=Null) || (Storage.scans.latest#$pair)
		return
	End if
	var $exclude : cs.ProductEntity:=($excludeID=0) ? Null : ds.Product.get($excludeID)
	var $run : Object:=This._find("unindexed"; 4D.Vector.new($values); $level; {where: $where; parameters: $parameters}; $exclude)
	var $ids : Collection:=$run.top.toCollection("ID").extract("ID")
	var $scans : Object:=Storage.scans
	Use ($scans)
		If ($scans[$pair]#Null)  // still the latest search
			$scans[$pair].ms:=$run.ms
			$scans[$pair].results:=$run.results
			$scans[$pair].top:=$ids.copy(ck shared; $scans)
			$scans[$pair].done:=True
		End if
	End use

Function _keepIndexed($pair : Text; $indexed : Object; $cold : Boolean)
	var $ids : Collection:=$indexed.top.toCollection("ID").extract("ID")
	var $scans : Object:=Storage.scans
	Use ($scans)
		If ($scans[$pair]#Null)  // still the latest search
			$scans[$pair].indexedMs:=$indexed.ms
			$scans[$pair].indexedTop:=$ids.copy(ck shared; $scans)
			$scans[$pair].indexedCold:=$cold
		End if
	End use

// Waits for the full scan of comparison $pair (10 minutes at most) and returns it as a Finder result,
// or Null when a newer search replaced it
Function finishScan($pair : Text) : Object
	var $t0 : Integer:=Milliseconds
	While (True)
		If (Storage.scans=Null) || (Storage.scans.latest#$pair) || (Storage.scans[$pair]=Null)
			return Null
		End if
		If (Storage.scans[$pair].done) || ((Milliseconds-$t0)>600000)
			break
		End if
		DELAY PROCESS(Current process; 15)  // a quarter of a second
	End while
	var $scan : Object:=Storage.scans[$pair]
	If (Not($scan.done))
		return Null
	End if
	var $common : Integer
	var $ID : Integer
	var $indexedTop : Collection:=($scan.indexedTop=Null) ? [] : $scan.indexedTop
	For each ($ID; $scan.top)
		$common+=Num($indexedTop.indexOf($ID)>=0)
	End for each
	var $result : Object:={pairID: $pair}
	$result.unindexed:=This._timed({method: "unindexed"; ms: $scan.ms; results: $scan.results})
	$result.indexed:={ms: $scan.indexedMs; cold: $scan.indexedCold}
	$result.topInCommon:=($scan.top.length=0) ? 100 : Round($common/$scan.top.length*100; 1)
	$result.speedup:=($scan.indexedMs=0) ? Null : Round($scan.ms/$scan.indexedMs; 1)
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
Function _find($method : Text; $vector : 4D.Vector; $level : Real; $filter : Object; $exclude : cs.ProductEntity) : Object  // $filter: a ProductFilter, or {where; parameters}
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
