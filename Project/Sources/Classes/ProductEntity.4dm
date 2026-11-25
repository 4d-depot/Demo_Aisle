Class extends Entity

// Open Food Facts keeps a language prefix on categories it has no English name for ("fr:craquelins…")
exposed Function get categoryName() : Text
	var $name : Text:=This.mainCategory
	If (Position(":"; $name)=3)
		$name:=Substring($name; 4)
	End if
	return Uppercase(Substring($name; 1; 1))+Substring($name; 2)

exposed Function get nutriBadge() : Text
	return cs.Format.me.nutriBadge(This.nutriScore)

exposed Function get dietBadge() : Text
	return cs.Format.me.dietBadge(This.labels)

// How many of the demo stores carry it
Function get storeCount() : Integer
	return Split string(This.inStockAt; " "; sk ignore empty strings).length

// "Marseille Vieux-Port, Lyon Part-Dieu…": the demo stores that carry the product
exposed Function get storeNames() : Text
	return ds.Store.query("code in :1 order by name"; Split string(This.inStockAt; " "; sk ignore empty strings)).name.join(", ")

exposed Function get allergenText() : Text
	var $listed : Text:=Replace string(This.allergens; ","; ", ")
	return (($listed="") || ($listed="none")) ? "No allergens listed" : ("Contains "+$listed)

// Products that read like this one, with the page's filters (in stock at the chosen store by default)
exposed Function substitutes($form : Object; $engine : Text) : Object
	return cs.RunReport.new(cs.Finder.me.similarTo(This; ds.Product.criteriaFrom($form); $engine)).forPage()
