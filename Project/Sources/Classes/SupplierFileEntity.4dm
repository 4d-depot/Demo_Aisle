Class extends Entity

// Matches every line against the catalog by meaning: "existing" when the closest product reaches the matching
// level and has the same brand, "review" when it reaches the level with another brand, "new" otherwise.
// Lines carry their vectors (embedded on arrival). All lines are matched with the index; the full scan is timed
// on the first 10 lines and projected. The known answers of these demo files give the accuracy.
Function check() : Object
	var $finder : cs.Finder:=cs.Finder.me
	var $indexedMs : Integer:=0
	var $line : cs.SupplierLineEntity
	For each ($line; This.lines)
		var $match : Object:=$finder.closest($line.embedding; $finder.levels.supplierMatch; "indexed"; Null)
		$indexedMs+=$match.ms
		$line.match:=$match.product
		$line.similarity:=Round($match.similarity; 3)
		$line.verdict:=($match.product=Null) ? "new" : (ds.Product.sameBrand($line.brand; $match.product.brand) ? "existing" : "review")
		$line.save()
	End for each
	var $scanMs : Integer:=0
	For each ($line; This.lines.orderBy("lineNumber").slice(0; 10))
		$scanMs+=$finder.closest($line.embedding; $finder.levels.supplierMatch; "unindexed"; Null).ms
	End for each
	This.status:="checked"
	This.save()
	return This.report($indexedMs; $scanMs/10)

// What the page shows about a checked file
Function report($indexedMs : Integer; $scanMsPerLine : Real) : Object
	var $format : cs.Format:=cs.Format.me
	var $lines : cs.SupplierLineSelection:=This.lines
	var $known : cs.SupplierLineSelection:=$lines.query("expected = :1"; "existing")
	var $knownFound : Integer:=0
	var $line : cs.SupplierLineEntity
	For each ($line; $known.query("verdict = :1"; "existing"))
		$knownFound+=Num($line.match.barcode=$line.expectedBarcode)
	End for each
	var $newLines : cs.SupplierLineSelection:=$lines.query("expected = :1"; "new")
	var $scanMs : Real:=$scanMsPerLine*$lines.length  // projected from the lines measured as a full scan
	return {\
		inCatalog: String($lines.query("verdict = :1"; "existing").length); \
		toReview: String($lines.query("verdict = :1"; "review").length); \
		newProducts: String($lines.query("verdict = :1"; "new").length); \
		indexTime: $format.duration($indexedMs); \
		scanTime: $format.estimate($scanMs); \
		speedup: ($indexedMs=0) ? "" : ("About "+String(Round($scanMs/$indexedMs; 0))+"× faster with the index"); \
		accuracy: "Of the "+String($known.length)+" lines we know are in the catalog, "+String($knownFound)+" were matched to the right product. Of the "+String($newLines.length)+" new products, "+String($newLines.query("verdict = :1"; "new").length)+" were marked new and "+String($newLines.query("verdict = :1"; "review").length)+" sent to review."; \
		lines: This.rows()}

// The lines as rows for the page: lines to review first, then new products, then those already in the catalog
Function rows() : Collection
	var $format : cs.Format:=cs.Format.me
	var $rows : Collection:=[]
	var $line : cs.SupplierLineEntity
	For each ($line; This.lines.orderBy("verdict desc, lineNumber asc"))
		$rows.push({name: $line.name; brand: $line.brand; imageUrl: $line.imageUrl; verdictBadge: $format.verdictBadge($line.verdict); \
			match: ($line.match=Null) ? "" : ($line.match.name+" · "+$line.match.brand); \
			similarity: ($line.match=Null) ? "" : (String(Round($line.similarity*100; 0))+"%")})
	End for each
	return $rows

// Adds the lines marked "new" to the catalog with their vectors, measured; they are not in any store yet
Function importNew() : Object
	var $t0 : Integer:=Milliseconds
	var $count : Integer:=0
	var $line : cs.SupplierLineEntity
	For each ($line; This.lines.query("verdict = :1 and barcode # :2"; "new"; ""))
		var $product : cs.ProductEntity:=ds.Product.new()
		var $attribute : Text
		For each ($attribute; ["barcode"; "name"; "brand"; "mainCategory"; "categories"; "ingredients"; "allergens"; "labels"; "nutriScore"; "countries"; "imageUrl"])
			$product[$attribute]:=$line[$attribute]
		End for each
		$product.batch:=100  // supplier onboarding
		$product.embedding:=$line.embedding
		$product.embeddingUnindexed:=$line.embedding
		$product.save()
		$count+=1
	End for each
	This.status:="imported"
	This.save()
	return {message: "Imported "+String($count)+" new products in "+cs.Format.me.duration(Milliseconds-$t0)+", index upkeep included. They are in the catalog now, not in any store yet."}

// Back to "received": the lines lose their verdict and match, so the file can be checked again
Function reopen()
	This.status:="received"
	This.save()
	var $line : cs.SupplierLineEntity
	For each ($line; This.lines)
		$line.verdict:=""
		$line.match_ID:=0
		$line.similarity:=0
		$line.save()
	End for each
