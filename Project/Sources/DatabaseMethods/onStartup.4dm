// Make sure the vector and keyword indexes exist (recreated if missing, nothing to do otherwise)
CALL WORKER("Aisle indexes"; Formula(ds.Product.ensureIndexes()))

Start  // the Aisle window (not in headless runs)
