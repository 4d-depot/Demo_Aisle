// Numbers and durations as the page shows them, in English whatever the system's number format
singleton Class constructor()

// "49,955"
Function count($number : Integer) : Text
	var $digits : Text:=String($number)
	var $grouped : Text:=""
	While (Length($digits)>3)
		$grouped:=","+Substring($digits; Length($digits)-2)+$grouped
		$digits:=Substring($digits; 1; Length($digits)-3)
	End while
	return $digits+$grouped

// "51 ms" or "1.8 s"
Function duration($milliseconds : Integer) : Text
	If ($milliseconds<1000)
		return String($milliseconds)+" ms"
	End if
	return String(Int($milliseconds/1000))+"."+String(Int(($milliseconds%1000)/100))+" s"

// "≈ 2 h 15 min", for a projected time shown on its own
Function estimate($milliseconds : Real) : Text
	return Replace string(This.approximately($milliseconds); "about "; "≈ ")

// "about 2 h 15 min", for projections
Function approximately($milliseconds : Real) : Text
	var $minutes : Integer:=Round($milliseconds/60000; 0)
	Case of
		: ($milliseconds<60000)
			return "about "+This.duration($milliseconds)
		: ($minutes<120)
			return "about "+String($minutes)+" min"
		: ($minutes<(48*60))
			return "about "+String($minutes\60)+" h "+String($minutes%60)+" min"
	End case
	return "about "+String(Round($minutes/1440; 1); "&xml")+" days"

// The Nutri-Score as a small colored pill, "" when there is none
Function nutriBadge($grade : Text) : Text
	var $colors : Object:={A: "038141"; B: "85BB2F"; C: "FECB02"; D: "EE8100"; E: "E63E11"}
	var $letter : Text:=Uppercase($grade)
	If ($colors[$letter]=Null)
		return ""
	End if
	return This.pill("Nutri-Score "+$letter; $colors[$letter]; ($letter="C") ? "3D2E00" : "FFFFFF"; 96)

// A supplier line's verdict as a colored pill
Function verdictBadge($verdict : Text) : Text
	var $styles : Object:={existing: ["In the catalog"; "EEF1F6"; "2A3142"]; review: ["Review"; "FFF1D6"; "8A5300"]; new: ["New product"; "E3F5EA"; "146C3C"]}
	var $style : Collection:=($styles[$verdict]=Null) ? ["Not checked"; "EEF1F6"; "535C70"] : $styles[$verdict]
	return This.pill($style[0]; $style[1]; $style[2]; 104)

// A rounded label as an SVG data URL, which an Image component can show (Qodly can't bind a class to data)
Function pill($label : Text; $fill : Text; $ink : Text; $width : Integer) : Text
	var $svg : Text:="<svg xmlns='http://www.w3.org/2000/svg' width='"+String($width)+"' height='24'><rect width='"+String($width)+"' height='24' rx='12' fill='#"+$fill+"'/>"+\
		"<text x='"+String($width/2)+"' y='16' font-family='Geist,Helvetica,Arial,sans-serif' font-size='12' font-weight='700' fill='#"+$ink+"' text-anchor='middle'>"+$label+"</text></svg>"
	return This._svgDataURL($svg)

// The diet label a product card shows first, from the Open Food Facts labels ("Vegetarian,Organic,EU Organic" gives "Organic")
Function dietBadge($labels : Text) : Text
	var $listed : Collection:=Split string($labels; ","; sk ignore empty strings+sk trim spaces)
	var $badge : Text
	For each ($badge; ["Organic"; "Vegan"; "Vegetarian"; "No gluten"; "Fair trade"])
		If ($listed.indexOf($badge)>=0)
			return ($badge="No gluten") ? "Gluten-free" : $badge
		End if
	End for each
	return ""

// A thin progress bar for $part of $whole (an SVG data URL an Image component can show)
Function meter($part : Integer; $whole : Integer) : Text
	var $width : Integer:=($whole=0) ? 0 : Round(400*$part/$whole; 0)
	var $svg : Text:="<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 400 10' preserveAspectRatio='none'>"+\
		"<rect width='400' height='10' rx='5' fill='#E4E0FB'/><rect width='"+String($width)+"' height='10' rx='5' fill='#6D5AE6'/></svg>"
	return This._svgDataURL($svg)

// An SVG as a data URL: only the characters that break a URL are escaped
Function _svgDataURL($svg : Text) : Text
	return "data:image/svg+xml;charset=utf-8,"+Replace string(Replace string(Replace string($svg; "#"; "%23"); "<"; "%3C"); ">"; "%3E")
