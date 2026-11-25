Class extends DataClass

// Looks for products of $category that have a near-identical twin anywhere in the catalog: similarity at the
// duplicate level and the same brand. Every product is checked with the vector index; the same check as a full
// scan is timed on a sample of 10 products and projected, because a full scan of a whole category takes minutes.
exposed Function check($category : Text) : Object
	var $finder : cs.Finder:=cs.Finder.me
	var $format : cs.Format:=cs.Format.me
	var $products : cs.ProductSelection:=ds.Product.query("mainCategory = :1"; $category)
	var $found : Integer:=0
	var $indexedMs : Integer:=0
	var $product : cs.ProductEntity
	For each ($product; $products)
		var $twin : Object:=$finder.closest($product.embedding; $finder.levels.duplicate; "indexed"; $product)
		$indexedMs+=$twin.ms
		If ($twin.product#Null) && ds.Product.sameBrand($product.brand; $twin.product.brand)
			$found+=Num(This._record($category; $product; $twin.product; $twin.similarity))
		End if
	End for each
	var $sample : cs.ProductSelection:=$products.slice(0; 10)
	var $scanMs : Integer:=0
	For each ($product; $sample)
		$scanMs+=$finder.closest($product.embedding; $finder.levels.duplicate; "unindexed"; $product).ms
	End for each
	var $catalog : Integer:=ds.Product.all().length
	var $perIndexed : Real:=$indexedMs/[$products.length; 1].max()
	var $perScan : Real:=$scanMs/[$sample.length; 1].max()
	return {\
		checked: $format.count($products.length); \
		found: String($found); \
		indexTime: $format.duration($indexedMs); \
		scanTime: $format.estimate($perScan*$products.length); \
		speedup: ($perIndexed=0) ? "" : ("About "+String(Round($perScan/$perIndexed; 0))+"× faster with the index"); \
		wholeCatalog: "Checking all "+$format.count($catalog)+" products: "+$format.approximately($perIndexed*$catalog)+" with the index, "+$format.approximately($perScan*$catalog)+" as a full scan"; \
		pairs: This.open($category)}

// The pairs still waiting for a decision in $category, as rows for the page
exposed Function open($category : Text) : Collection
	var $rows : Collection:=This.query("category = :1 and status = :2 order by similarity desc"; $category; "open").toCollection(\
		"ID, similarity, first.name, first.brand, first.imageUrl, second.name, second.brand, second.imageUrl")
	var $row : Object
	For each ($row; $rows)
		$row.similarity:=String(Round($row.similarity*100; 0))+"%"
	End for each
	return $rows

// The reviewer's decision on pair $ID ("duplicate" or "different"); returns the pairs still open
exposed Function decideOn($ID : Integer; $decision : Text) : Collection
	return This.get($ID).decide($decision)

// Saves a pair once, whichever product of it was checked first
Function _record($category : Text; $one : cs.ProductEntity; $other : cs.ProductEntity; $similarity : Real) : Boolean
	var $first : Integer:=[$one.ID; $other.ID].min()
	var $second : Integer:=[$one.ID; $other.ID].max()
	If (This.query("first_ID = :1 and second_ID = :2"; $first; $second).length>0)
		return False
	End if
	var $pair : cs.DuplicatePairEntity:=This.new()
	$pair.category:=$category
	$pair.first_ID:=$first
	$pair.second_ID:=$second
	$pair.similarity:=Round($similarity; 3)
	$pair.status:="open"
	$pair.foundAt:=String(Timestamp)
	$pair.save()
	return True
