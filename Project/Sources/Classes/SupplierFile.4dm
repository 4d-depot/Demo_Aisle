Class extends DataClass

// Called by the page with the ID chosen in the file list (a select sends it as text)
exposed Function checkFile($ID : Text) : Object
	return This.get(Num($ID)).check()

exposed Function importFile($ID : Text) : Object
	return This.get(Num($ID)).importNew()

// After a catalog reset, files can be checked and imported again
Function reopenAll()
	var $file : cs.SupplierFileEntity
	For each ($file; This.all())
		$file.reopen()
	End for each
