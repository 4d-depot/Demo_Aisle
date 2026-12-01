Class extends DataClass

// Moves one batch of staged products into the catalog. The vector goes into "embedding", which has the
// vector index, and into "embeddingUnindexed", which has none: a demo-only copy that lets the app run every
// search both ways on the same data. A real application keeps only the indexed field.
Function importBatch($batch : Integer) : Object
	var $attributes : Collection:=OB Keys(ds.StagedProduct).filter(Formula(Not(["ID"; "embedding"].includes($1.value))))
	var $t0 : Integer:=Milliseconds
	var $staged : cs.StagedProductEntity
	var $count : Integer:=0
	var $batchProducts : cs.StagedProductSelection:=ds.StagedProduct.query("batch = :1"; $batch)
	This._progress(0; $batchProducts.length)
	For each ($staged; $batchProducts)
		var $product : cs.ProductEntity:=This.new()
		var $attribute : Text
		For each ($attribute; $attributes)
			$product[$attribute]:=$staged[$attribute]
		End for each
		$product.embedding:=$staged.embedding
		$product.embeddingUnindexed:=$staged.embedding
		$product.save()
		$count+=1
		If ($count%500=0)
			This._progress($count; $batchProducts.length)
		End if
	End for each
	return {batch: $batch; products: $count; ms: Milliseconds-$t0}

// Creates the indexes the structure cannot declare: the cosine vector index on "embedding"
// and the keyword index on the store codes of "inStockAt". Returns the build time of each one created.
Function ensureIndexes() : Object
	var $built : Object:={}
	var $indexes : Collection:=This.getIndexes()
	ARRAY POINTER($fields; 1)
	var $t0 : Integer
	If (Not(This.hasVectorIndex()))
		$t0:=Milliseconds
		$fields{1}:=->[Product]embedding
		CREATE INDEX([Product]; $fields; Vector cosine index; "embedding_cosine")
		$built.embeddingMs:=Milliseconds-$t0
	End if
	If ($indexes.query("kind = :1"; "keywords").length=0)
		$t0:=Milliseconds
		$fields{1}:=->[Product]inStockAt
		CREATE INDEX([Product]; $fields; Keywords index; "inStockAt_keywords")
		$built.inStockAtMs:=Milliseconds-$t0
	End if
	return $built

// Whether the cosine vector index on "embedding" exists (index type 4)
Function hasVectorIndex() : Boolean
	return This.getIndexes().query("type = :1"; 4).length>0

// Size of the vector index files on disk, in MB
Function vectorIndexMB() : Integer
	return Round(Folder(fk data folder).folder("data.4DVI").files(fk recursive).sum("size")/1048576; 0)

// ---------- called by the Aisle page ----------

// Typed words: a search by meaning with the page's filters, measured ($engine: "indexed", "unindexed" or "compare").
// No words: the filtered catalog page by page. $form.sort: "" (closest match, or most scanned when browsing),
// "nutri" (best Nutri-Score first) or "stores" (most stores first). $page: a number, or text from a hard-coded parameter.
// $threshold: "limited" (0.45, the default) or "strict" (0.97, near-identical matches only).
exposed Function search($text : Text; $form : Object; $engine : Text; $page : Variant; $threshold : Text) : Object
	// Picking an example sets the threshold and searches, so the page can send the same search twice at once.
	// The second call waits for the first one and returns its report instead of running the search again.
	var $key : Text:=JSON Stringify([$text; $form; $engine; String($page); $threshold])
	var $repeat : Boolean:=False
	If (Storage.lastSearch=Null)
		Use (Storage)
			Storage.lastSearch:=New shared object("key"; ""; "at"; 0; "report"; "")
		End use
	End if
	Use (Storage.lastSearch)
		$repeat:=(Storage.lastSearch.key=$key) && (Abs(Milliseconds-Storage.lastSearch.at)<3000)
		If (Not($repeat))
			Storage.lastSearch.key:=$key
			Storage.lastSearch.at:=Milliseconds
			Storage.lastSearch.report:=""
		End if
	End use
	If ($repeat)
		var $t0 : Integer:=Milliseconds
		While ((Milliseconds-$t0)<120000) && (Storage.lastSearch.key=$key)
			If (Storage.lastSearch.report#"")
				return JSON Parse(Storage.lastSearch.report)
			End if
			DELAY PROCESS(Current process; 6)
		End while
	End if
	var $done : Object:=This._search($text; $form; $engine; $page; $threshold)
	Use (Storage.lastSearch)
		If (Storage.lastSearch.key=$key)
			Storage.lastSearch.report:=JSON Stringify($done)
		End if
	End use
	return $done

Function _search($text : Text; $form : Object; $engine : Text; $page : Variant; $threshold : Text) : Object
	var $criteria : Object:=This.criteriaFrom($form)
	var $sort : Text:=($form=Null) ? "" : String($form.sort)
	var $result : Object
	If (Replace string($text; " "; "")="")
		$result:=This._browse($criteria; $sort; ($page=Null) ? 1 : Num($page))
	Else
		$result:=cs.Finder.me.searchText($text; $criteria; $engine; $threshold)
		Case of
			: ($sort="nutri")
				$result.products:=$result.products.orderBy("nutriRank asc, match desc")
			: ($sort="stores")
				$result.products:=$result.products.orderBy("storeCount desc, match desc")
		End case
	End if
	var $report : Object:=cs.RunReport.new($result).forPage()
	$report.trend:=cs.Finder.me.trend()
	This._keepReport($report)
	return $report

// One page of the filtered catalog, most scanned products first; nothing is searched, so nothing is measured
Function _browse($criteria : Object; $sort : Text; $page : Integer) : Object
	var $filter : cs.ProductFilter:=cs.ProductFilter.new($criteria)
	var $products : cs.ProductSelection:=$filter.products()
	Case of
		: ($sort="nutri")
			$products:=$products.orderByFormula(Formula((This.nutriScore="") ? "z" : This.nutriScore))
		: ($sort="stores")
			$products:=$products.orderByFormula(Formula(Length(This.inStockAt)); dk descending)
		Else
			$products:=$products.orderBy("ID asc")
	End case
	var $size : Integer:=cs.Finder.me.topCount
	var $pages : Integer:=($products.length+$size-1)\$size
	$page:=($page>$pages) ? $pages : $page
	$page:=($page<1) ? 1 : $page
	return {total: $products.length; page: $page; pages: $pages; filters: $filter.summary; \
		products: cs.Finder.me.rows($products.slice(($page-1)*$size; $page*$size); Null)}

// ---------- the Full scan tile ----------
// Every search event on the page chains finishScan after search. A comparison answers with the indexed result
// first (pending); finishScan waits for its full scan, run at the same time, and returns the completed report.
// Storage.lastReport keeps the latest report, so a call for an older search never puts that older search back.

exposed Function finishScan($report : Object) : Object
	If (($report=Null) || Not(Bool($report.pending)))
		return $report
	End if
	var $result : Object:=cs.Finder.me.finishScan(String($report.pairID))
	If ($result=Null)  // a newer search replaced this one
		return ((Storage.lastReport=Null) || (Storage.lastReport.json="")) ? $report : JSON Parse(Storage.lastReport.json)
	End if
	var $format : cs.Format:=cs.Format.me
	var $done : Object:=OB Copy($report)
	$done.pending:=False
	$done.measuring:=""
	$done.scanTime:=$format.duration($result.unindexed.ms)
	$done.speedup:=cs.RunReport.new($result)._speedup()
	$done.agreement:=($result.topInCommon=100) ? "Same results both ways" : (String($result.topInCommon; "&xml")+"% of the top results in common")
	$done.trend:=cs.Finder.me.trend()
	This._keepReport($done)
	return $done

Function _keepReport($report : Object)
	If (Storage.lastReport=Null)
		Use (Storage)
			Storage.lastReport:=New shared object("json"; "")
		End use
	End if
	Use (Storage.lastReport)
		Storage.lastReport.json:=JSON Stringify($report)
	End use

// The product a result card stands for
exposed Function open($ID : Integer) : cs.ProductEntity
	return This.get($ID)

// What the engine and the data are, read from the structure and the data themselves
exposed Function engineFacts() : Object
	var $format : cs.Format:=cs.Format.me
	var $size : Integer:=This.all().length
	return {\
		catalog: $format.count($size)+" products in the catalog"; \
		catalogSize: $format.count($size)+" products"; \
		stagedCount: $format.count(ds.StagedProduct.all().length-$size); \
		indexSize: This.hasVectorIndex() ? ($format.count(This.vectorIndexMB())+" MB") : "No index"; \
		task: This.taskStatus(); \
		progress: This._taskProgress()}

// The page's filter form as engine criteria.
// Form: {category; nutri ("a,b" or "a,b,c"); avoid ("nuts", "milk", "gluten", "eggs", "soy"); diet ("any", "vegan",
// "vegetarian", "organic"); store (code); inStockOnly}. Empty values mean "any".
Function criteriaFrom($form : Object) : Object
	If ($form=Null)
		return {}
	End if
	var $allergens : Object:={nuts: ["nuts"; "peanuts"]; milk: ["milk"]; gluten: ["gluten"]; eggs: ["eggs"]; soy: ["soybeans"]}
	return {category: String($form.category); \
		nutriScores: Split string(String($form.nutri); ","; sk ignore empty strings); \
		avoidAllergens: ($allergens[String($form.avoid)]=Null) ? [] : $allergens[String($form.avoid)]; \
		labels: ((String($form.diet)="") || (String($form.diet)="any")) ? [] : [$form.diet]; \
		store: (String($form.inStockOnly)="true") ? String($form.store) : ""}  // the switch sends True; String() compares it as "True"

// The filter form as the page starts, for "Clear all"
exposed Function defaultFilters() : Object
	return {category: ""; nutri: ""; avoid: ""; diet: ""; store: "S07"; inStockOnly: False; sort: ""}

// The filter form with one value changed: the diet chips have their own source on the page, because a radio's
// change event fires before the value is written into a nested attribute
exposed Function withFilter($form : Object; $name : Text; $value : Text) : Object
	var $changed : Object:=OB Copy($form)
	$changed[$name]:=$value
	return $changed

// Same brand, ignoring case and accents ("BÉNÉDICTA" and "Bénédicta")
Function sameBrand($first : Text; $second : Text) : Boolean
	return ($first#"") && (Compare strings($first; $second; sk case insensitive+sk diacritic insensitive)=0)

// ---------- catalog growth (Under the hood) ----------
// A batch takes minutes, so the page starts the work in a background worker and reads its progress from Storage.

exposed Function grow() : Object
	return This._inBackground("grow"; "Adding the next 50,000 products from supplier staging")

exposed Function reset() : Object
	return This._inBackground("reset"; "Going back to the 50,000 products the catalog starts with")

// The result of the last background task ("" while one runs: _taskProgress describes it then)
Function taskStatus() : Text
	return ((Storage.catalogTask=Null) || (Storage.catalogTask.running)) ? "" : Storage.catalogTask.message

// Waits up to $seconds while the background task runs, then returns the facts.
// The page chains a few of these calls, so it shows the progress live and its loader stays on until the work is done.
exposed Function followTask($seconds : Variant) : Object  // a number, or text from a hard-coded parameter
	var $until : Integer:=Milliseconds+(Num($seconds)*1000)
	While (Storage.catalogTask#Null) && (Storage.catalogTask.running) && (Milliseconds<$until)
		DELAY PROCESS(Current process; 30)  // half a second
	End while
	return This.engineFacts()

// The running task as the page's progress block: a big count, what is happening, a bar (all "" when nothing runs)
Function _taskProgress() : Object
	var $task : Object:=Storage.catalogTask
	If ($task=Null) || (Not($task.running))
		return {count: ""; label: ""; bar: ""}
	End if
	If ($task.total=Null)  // removing products is one operation: no count to show
		return {count: "Working…"; label: $task.message; bar: ""}
	End if
	var $format : cs.Format:=cs.Format.me
	return {count: $format.count($task.done)+" of "+$format.count($task.total); label: $task.message+" ("+String(Round($task.done/$task.total*100; 0))+"%)"; \
		bar: $format.meter($task.done; $task.total)}

Function _progress($done : Integer; $total : Integer)
	If (Storage.catalogTask#Null)
		Use (Storage.catalogTask)
			Storage.catalogTask.done:=$done
			Storage.catalogTask.total:=$total
		End use
	End if

Function _inBackground($task : Text; $label : Text) : Object
	If (Storage.catalogTask#Null) && (Storage.catalogTask.running)
		return {message: "Still working: "+Storage.catalogTask.message}
	End if
	Use (Storage)
		Storage.catalogTask:=New shared object("running"; True; "message"; $label)
	End use
	CALL WORKER("Aisle catalog"; Formula(ds.Product._runTask($1)); $task)
	return {message: Storage.catalogTask.message}

Function _runTask($task : Text)
	var $result : Object:=($task="grow") ? This.growNow() : This.resetNow()
	Use (Storage.catalogTask)
		Storage.catalogTask.running:=False
		Storage.catalogTask.message:=$result.message
	End use

// Moves the next supplier batch of about 50,000 products from staging into the catalog, measured
Function growNow() : Object
	var $format : cs.Format:=cs.Format.me
	var $next : Integer:=Num(This.query("batch < :1"; 100).max("batch"))+1  // supplier imports use batch 100
	If ($next>9)
		return {message: "The whole catalog is loaded: "+$format.count(This.all().length)+" products."}
	End if
	var $import : Object:=This.importBatch($next)
	return {message: "Added "+$format.count($import.products)+" products in "+$format.duration($import.ms)+\
		", index upkeep included ("+String(Round($import.ms/$import.products; 1); "&xml")+" ms per product). The catalog now has "+$format.count(This.all().length)+" products."}

// Back to the starting catalog: imported batches and supplier products leave, supplier files can be checked again
Function resetNow() : Object
	var $t0 : Integer:=Milliseconds
	var $leaving : cs.ProductSelection:=This.query("batch # :1"; 0)
	var $count : Integer:=$leaving.length
	ds.DuplicatePair.query("first.batch # :1 or second.batch # :1"; 0).drop()
	$leaving.drop()
	ds.SupplierFile.reopenAll()
	var $format : cs.Format:=cs.Format.me
	return {message: "Removed "+$format.count($count)+" products in "+$format.duration(Milliseconds-$t0)+". The catalog is back to "+$format.count(This.all().length)+" products."}
