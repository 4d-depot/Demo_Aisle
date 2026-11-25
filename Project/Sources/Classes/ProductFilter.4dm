// The ordinary criteria a user combines with a search by meaning, turned into an ORDA query fragment.
// Values always go through named placeholders, never into the query string.
// Criteria: {category: Text; nutriScores: Collection; avoidAllergens: Collection; labels: Collection; store: Text}
property where : Text  // "" when there is no criterion
property parameters : Object
property summary : Text  // for people: "Nutri-Score A, B · no nuts · in stock at Marseille Vieux-Port"

Class constructor($criteria : Object)
	var $parts : Collection:=[]
	var $words : Collection:=[]
	This.parameters:={}
	If ($criteria=Null)
		$criteria:={}
	End if
	If (String($criteria.category)#"")
		This._add($parts; "mainCategory = :category"; "category"; $criteria.category)
		$words.push($criteria.category)
	End if
	If ($criteria.nutriScores#Null) && ($criteria.nutriScores.length>0)
		This._add($parts; "nutriScore in :nutriScores"; "nutriScores"; $criteria.nutriScores)
		$words.push("Nutri-Score "+Uppercase($criteria.nutriScores.join(", ")))
	End if
	var $i : Integer
	If ($criteria.avoidAllergens#Null)
		For ($i; 0; $criteria.avoidAllergens.length-1)
			This._add($parts; "not(allergens = :allergen"+String($i)+")"; "allergen"+String($i); "@"+$criteria.avoidAllergens[$i]+"@")
			$words.push("no "+$criteria.avoidAllergens[$i])
		End for
	End if
	If ($criteria.labels#Null)
		For ($i; 0; $criteria.labels.length-1)
			This._add($parts; "labels = :label"+String($i); "label"+String($i); "@"+$criteria.labels[$i]+"@")
			$words.push(Uppercase(Substring($criteria.labels[$i]; 1; 1))+Substring($criteria.labels[$i]; 2))  // "Vegan"
		End for
	End if
	If (String($criteria.store)#"")
		This._add($parts; "inStockAt % :store"; "store"; $criteria.store)
		var $store : cs.StoreEntity:=ds.Store.query("code = :1"; $criteria.store).first()
		$words.push("in stock at "+(($store=Null) ? $criteria.store : $store.name))
	End if
	This.where:=$parts.join(" and ")
	This.summary:=$words.join(" · ")

// The catalog products that pass the criteria
Function products() : cs.ProductSelection
	return (This.where="") ? ds.Product.all() : ds.Product.query(This.where; {parameters: This.parameters})

// How many catalog products pass the criteria alone: the candidates a full scan has to compare
Function candidates() : Integer
	return This.products().length

Function _add($parts : Collection; $criterion : Text; $name : Text; $value : Variant)
	$parts.push($criterion)
	This.parameters[$name]:=$value
