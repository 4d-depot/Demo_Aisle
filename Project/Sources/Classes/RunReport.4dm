// Turns a Finder result (or a catalog page from Product.search) into what the Aisle page shows:
// the cards, the counts, the measured times and the plain-language lines around them.
// Used by the search and by the substitutes, so both report runs the same way.
property result : Object

Class constructor($result : Object)
	This.result:=$result

Function forPage() : Object
	var $format : cs.Format:=cs.Format.me
	var $r : Object:=This.result
	var $browsing : Boolean:=($r.total#Null)  // a catalog page: nothing was searched or measured
	var $page : Object:={products: $r.products}  // no shared references: 4D would send the object in binary form

	$page.count:=$browsing ? ($format.count($r.total)+(($r.total=1) ? " product" : " products")) : ($format.count($r.products.length)+" shown of "+$format.count(This._results())+" that match")
	$page.filters:=($r.filters="") ? "No filters" : $r.filters
	$page.pageLabel:=($browsing && ($r.pages>1)) ? ("Page "+$format.count($r.page)+" of "+$format.count($r.pages)) : ""
	$page.previousPage:=$browsing ? ($r.page-1) : 0
	$page.nextPage:=$browsing ? ($r.page+1) : 0
	$page.empty:=This._empty($browsing)
	$page.hint:=$browsing ? "Most scanned products first. Type what you need to search by meaning and compare the index with a full scan." : ""
	$page.candidates:=$browsing ? "" : ("Filters kept "+$format.count($r.candidates)+" of "+$format.count($r.catalogSize)+" products")

	// measured times
	$page.found:=$browsing ? "" : ("in "+$format.duration((($r.indexed#Null) ? $r.indexed : $r.unindexed).ms))
	$page.pending:=Bool($r.pending)  // the full scan of a comparison is still running: Product.finishScan reports it
	$page.pairID:=String($r.pairID)
	$page.measuring:=$page.pending ? "1" : ""  // read by the page's CSS: only the Full scan tile shows it is busy
	$page.scanTime:=$page.pending ? "Measuring…" : (($r.unindexed=Null) ? "—" : $format.duration($r.unindexed.ms))
	$page.indexTime:=($r.indexed=Null) ? "—" : $format.duration($r.indexed.ms)
	$page.speedup:=$page.pending ? "Full scan still running…" : This._speedup()
	$page.agreement:=($r.speedup=Null) ? "" : (($r.topInCommon=100) ? "Same results both ways" : (String($r.topInCommon; "&xml")+"% of the top results in common"))

	// the closest product: the insight line, the hero photos, "Explore similar products"
	var $top : Object:=$r.products.first()
	$page.topID:=($top=Null) ? 0 : $top.ID
	$page.topMatch:=(($top=Null) || $browsing) ? "" : ("Closest match: "+$top.name+" ("+String($top.match)+"%)")
	var $pictures : Collection:=$r.products.slice(0; 3).extract("imageUrl")
	var $number : Integer
	For ($number; 1; 3)
		$page["picture"+String($number)]:=($pictures.length>=$number) ? $pictures[$number-1] : ""
	End for
	return $page

Function _results() : Integer
	return (This.result.indexed#Null) ? This.result.indexed.results : This.result.unindexed.results

// What the page says when nothing is shown
Function _empty($browsing : Boolean) : Text
	Case of
		: (This.result.products.length>0)
			return ""
		: ($browsing)
			return "No products match these filters"
		: (This.result.action="similar")
			return "No close substitutes with these filters"
	End case
	return "Nothing close enough to these words"

// The ratio, said plainly; a first run after a restart reads from disk, so it says so
Function _speedup() : Text
	var $r : Object:=This.result
	If ($r.speedup=Null)
		return ""
	End if
	If ($r.speedup<1)
		return "The full scan won: the filters left too few products for the index to pay off"
	End if
	var $cold : Boolean:=Bool($r.unindexed.cold) || Bool($r.indexed.cold)
	return String($r.speedup; "&xml")+"× faster with the index"+($cold ? " (first search since 4D started: data read from disk)" : "")
