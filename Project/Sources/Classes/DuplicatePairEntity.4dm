Class extends Entity

// The reviewer's decision: "duplicate" or "different"
exposed Function decide($decision : Text) : Collection
	This.status:=$decision
	This.save()
	return ds.DuplicatePair.open(This.category)
