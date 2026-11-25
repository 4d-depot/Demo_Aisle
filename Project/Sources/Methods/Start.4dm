// Opens the Aisle window: what the app is, whether it is ready, and links to the app and to Qodly Studio.
// Called by On Startup without a parameter; runs itself in the application process with one.
#DECLARE($params : Object)

var $title : Text:="Aisle"
var $window : Integer

If (Application info.headless)  // a headless run has no screen
	return 
End if

If (Count parameters=0)
	// already open: bring it to the front instead of opening a second one
	ARRAY LONGINT($windows; 0)
	WINDOW LIST($windows)
	var $i : Integer
	For ($i; 1; Size of array($windows))
		$window:=$windows{$i}
		If (Window process($window)=1) && (Get window title($window)=$title)
			var $left; $top; $right; $bottom : Integer
			GET WINDOW RECT($left; $top; $right; $bottom; $window)
			CALL FORM($window; Formula(SET WINDOW RECT($left; $top; $right; $bottom; $window)))
			return 
		End if
	End for
	CALL WORKER(1; Current method name; {})
Else
	$window:=Open form window("Welcome"; Plain form window; Horizontally centered; Vertically centered)
	SET WINDOW TITLE($title; $window)
	DIALOG("Welcome"; $params; *)
End if
