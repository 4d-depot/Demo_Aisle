# Aisle

See what the vector index changes on a retail catalog of 500,000 real products, with [4D AIKit](https://developer.4d.com/docs/aikit/overview), [4D.Vector](https://developer.4d.com/docs/API/VectorClass), [ORDA vector queries](https://developer.4d.com/docs/API/DataClassClass#query-by-vector-similarity) and [vector indexing](https://developer.4d.com/docs/commands/create-index) (4D 21 R5).

Every search runs both ways on the same data: the indexed search first, so its results appear right away, then the full scan, timed on its own. At 500,000 products on a busy 4D Server: about a third of a second instead of 14 seconds, with the same results.

> **Get the data first:** [Data.zip](https://github.com/4d-depot/Demo_Aisle/releases/latest/download/Data.zip) (906 MB) holds all 500,000 products, already vectorized. The catalog starts with 50,000 and grows from **Under the hood**. Unzip it next to `Project`.

What the demo measures, with and without the index:

* **Search**, alone or combined with category, Nutri-Score, diet, allergen and store filters.
* **Substitutes** for the product you opened.
* **Supplier matching**: each line of a supplier's price list matched to a product you already sell, or flagged as new.
* **Duplicate check**: the same product entered twice, found anywhere in the catalog.
* **A growing catalog**: from 50,000 to 500,000 products, measured at every step.

The interface is built with 4D Qodly Pro.

> Products come from [Open Food Facts](https://world.openfoodfacts.org) (database: ODbL 1.0, contents: DbCL 1.0, images: CC BY-SA). Data.zip is derived from Open Food Facts and offered under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1.0/). Stores and stock levels are fictional.

## Installing and Using a 4D Project

### Pre-requisites

* **4D 21 R5 or later.** Download the latest **Release** version of 4D from: https://us.4d.com/product-download  
  Or the latest **Beta** version from: https://discuss.4d.com
* Follow the activation steps for 4D here: https://developer.4d.com/docs/GettingStarted/installation
* **OpenAI API key (optional)**: only needed to search your own words. Create one at [platform.openai.com](https://platform.openai.com/account/api-keys). Never share it publicly.

### Steps to Run the Project

* Clone or download this repository. Need help? Check out [this blog post](https://blog.4d.com/github-4d-depot/).
* Unzip [Data.zip](https://github.com/4d-depot/Demo_Aisle/releases/latest/download/Data.zip) in the project folder, next to `Project`.
* Open the project in 4D with **File > Open Project**. More details: [Open a project](https://developer.4d.com/docs/GettingStarted/creating#opening-a-project)
* Allow Qodly Studio: **File > Web Administration > Settings…**, then check **Enable access to Qodly Studio**. More details: [Qodly Studio](https://developer.4d.com/docs/WebServer/qodly-studio)
* Optional, to search your own words: **Design > Settings… > AI > Providers**, add a provider with the base URL `https://api.openai.com/v1/` and your API key. Then in **Model Aliases**, add:

  | Alias | Model | Used for |
  |---|---|---|
  | `embedding` | `text-embedding-3-small` | Vectors for the words you search |

* In the welcome window, click **Open Aisle**.

### Play with the demo

* **Warm it up first:** the first searches after you open the app run slower. Run each search two or three times.
* **Search:** click the search box and pick a vectorized search, or type your own words. Vectorized searches work without an API key. Switch between **Lenient 0.45** (close in meaning, for typed searches) and **Strict 0.97** (near-identical only, for exact matches); the Strict examples search a full product description. Results appear as soon as the index answers. The **Vector search performance** panel on the right then shows the full scan's time and the speedup when it finishes.
* **Substitutes:** open a product to see what could replace it.
* **Suppliers:** pick a price list and click **Match to the catalog**.
* **Duplicates:** pick a category, click **Check for duplicates**, then mark each pair as the same product or not.
* **Grow the catalog:** in **Under the hood**, click **Add 50,000 products** (about three minutes per batch), wait a few minutes for the index to settle, and run the same search again. Repeat up to 500,000.
* **Timing:** run Suppliers and Duplicates before growing the catalog. At 50,000 products each takes under a minute. At 500,000, matching a price list takes about five minutes, and a duplicate check on a large category like Biscuits can take an hour or more.

Choose **Design > Qodly Studio…** to see how the pages are built, and **Mode > Return to Design Mode** to view the code.

## A note on the numbers

The figures above come from 4D Server on a MacBook Pro (6-core Intel Core i7, 16 GB of RAM, 4 GB of cache) with five simulated users working at the same time: three searching, one browsing filtered pages, one running reports. At each catalog size the index was built fresh, and each figure is the run closest to the middle of 10 measured runs. At 500,000 products, a search in the user's own words went from 14.2 s to 0.33 s (43×), and an exact-match search from 13.7 s to 40 ms (343×).

Your times depend on your data, hardware, cache size and server load, so read the gain, not the seconds.
