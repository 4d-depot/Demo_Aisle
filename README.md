# Aisle

Search a retail catalog of 500,000 real products by meaning with [4D AIKit](https://developer.4d.com/docs/aikit/overview), [4D.Vector](https://developer.4d.com/docs/API/VectorClass), ORDA vector queries and [vector indexing](https://blog.4d.com/vector-indexing-in-4d-faster-similarity-search-for-4d-vector-fields/) (4D 21 R5)

Type "milk for someone who can't digest lactose" and Aisle finds lactose-free milks, even when their labels are in another language and use none of the words you typed. Every search runs twice on the same data, once with the vector index and once as a full scan, so you see what the index changes: at 500,000 products, under half a second instead of about 17 seconds, with the same results.

What the demo shows:

* **Vector index vs full scan**: the same ORDA query on two fields that hold the same vector, one indexed and one not, timed side by side.
* **Search by meaning with filters**: a vector query combined with category, Nutri-Score, diet, allergen and store stock filters.
* **Substitutes**: products that read like the one you opened.
* **Supplier matching**: each line of a supplier's price list, written the supplier's way and often without a barcode, is matched to a product you already sell or flagged as new, so only the new products are imported.
* **Duplicates**: the same product entered twice, found anywhere in the catalog, then confirmed by a person.
* **A growing catalog**: grow it from 50,000 to 500,000 products and watch both times change.
* **Model aliases** (Settings > AI): the code asks for "embedding", never for a model.

The interface is built with 4D Qodly Pro.

> Products come from [Open Food Facts](https://world.openfoodfacts.org) (database: ODbL 1.0, contents: DbCL 1.0, images: CC BY-SA). Stores and stock levels are fictional.

## Installing and Using a 4D Project

### Pre-requisites

* **4D 21 R5 or later.** Download the latest **Release** version of 4D from: https://us.4d.com/product-download  
  Or the latest **Beta** version from: https://discuss.4d.com
* Follow the activation steps for 4D here: https://developer.4d.com/docs/GettingStarted/installation
* **OpenAI API key (optional)**: the products are already vectorized and indexed. A key is only needed to search your own words.  
  - You can generate one by creating an account at: [https://platform.openai.com/account/api-keys](https://platform.openai.com/account/api-keys)  
  - **Best practices for API key usage**:
    - Never share your key publicly (e.g., in GitHub repositories).
    - Monitor your usage on the OpenAI dashboard to avoid unexpected charges.
    - Consider setting usage limits or alerts on your OpenAI account.

### Steps to Run the Project

* Clone or download the GitHub repository containing the 4D project to your local machine. Need help? Check out [this blog post](https://blog.4d.com/github-4d-depot/).
* Download the data file: [Data.zip](LINK) and unzip it in the project folder, next to `Project`. The catalog starts with 50,000 products. The other 450,000 wait in staging, already vectorized, so you can grow the catalog to 500,000 from the app.
* Open the 4D project in 4D by navigating to **File > Open Project**. More details here: [Open a project](https://developer.4d.com/docs/GettingStarted/creating#opening-a-project)
* Allow Qodly Studio: **File > Web Administration > Settings…**, then check **Enable access to Qodly Studio**. More details here: [Qodly Studio](https://developer.4d.com/docs/WebServer/qodly-studio)
* To search your own words, add your OpenAI API key: **Design > Settings… > AI > Providers**, add a provider with the base URL `https://api.openai.com/v1/` and enter your API key. Then in **Model Aliases**, add this alias on that provider:

  | Alias | Model | Used for |
  |---|---|---|
  | `embedding` | `text-embedding-3-small` | Vectors for the words you search |

  Each new search is sent to OpenAI once, then saved, so the same words never call OpenAI again. The welcome window shows whether a key is set.
* In the welcome window, click **Open Aisle**. The catalog opens with 50,000 products.
* Play with this demo:
  - Warm it up first: the first searches after you open the app run slower. Run each search two or three times to see the speed a running application gives your users all day.
  - Try a saved search, which works without a key: "milk for someone who can't digest lactose", "gluten free pasta for kids", "sparkling mineral water in a glass bottle", "vegan alternative to cheese" or "something sweet for a diabetic".
  - The **Vector search performance** panel on the right times each search both ways (**Compare both** is selected by default).
  - Open a product to see its substitutes.
  - In **Suppliers**, pick a supplier's price list and click **Match to the catalog**. Each line is matched to a product you already sell or flagged as new, and the new ones are one click from your catalog.
  - In **Duplicates**, pick a category and click **Check for duplicates** to catch products entered twice, then mark each pair as the same product or not.
  - Run Suppliers and Duplicates early: at 50,000 products each finishes in under a minute. At 500,000, matching a price list takes about five minutes, and a duplicate check on a large category like Biscuits can run for an hour or more.
  - In **Under the hood**, click **Add 50,000 products** (each batch takes about three minutes to load), give the index a few minutes to settle, then run the same search again. Repeat up to 500,000 and see how search time changes with size.
* Choose **Design > Qodly Studio…** to see how the pages are built, and **Mode > Return to Design Mode** to view the code.

By following these steps, you will be able to successfully install and run the 4D project.
