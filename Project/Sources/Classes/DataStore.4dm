Class extends DataStoreImplementation

// Force login is on (4D's default for Qodly), so a guest session can call only this function.
// The demo has no accounts: every visitor joins as a member of the catalog team.
exposed Function authentify() : Text
	Session.setPrivileges("catalogTeam")
	return "catalogTeam"
