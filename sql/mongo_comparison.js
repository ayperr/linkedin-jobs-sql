// =====================================================================================
// "Same question, two engines": top 3 job functions per industry, by number of postings.
// PostgreSQL version: analytics.top_functions_per_industry (sql/04_insights.sql).
// MongoDB version below assumes the document model Mongo would push us toward: one document
// per posting, with industries and functions embedded as arrays:
//   { _id: 3884428798, title: "...", industries: ["Hospitals and Health Care"],
//     functions: ["Health Care Provider", "Other"], pay: {...}, company: {...} }
// Same filters and tie-break (postings desc, then function name), so results match.
// =====================================================================================

db.postings.aggregate([
  { $unwind: "$industries" },
  { $unwind: "$functions" },
  { $group: { _id: { industry: "$industries", fn: "$functions" }, postings: { $sum: 1 } } },
  { $sort: { "_id.industry": 1, postings: -1, "_id.fn": 1 } },
  { $group: { _id: "$_id.industry", top: { $push: { fn: "$_id.fn", postings: "$postings" } } } },
  { $project: { _id: 0, industry: "$_id", top3: { $slice: ["$top", 3] } } },
  { $sort: { industry: 1 } }
]);

// What the comparison shows (slide "Different ways to get the insight"):
// - Readability: SQL states the ranking directly (ROW_NUMBER() OVER (PARTITION BY industry ...));
//   Mongo needs two $unwind stages, two $group stages and a $slice to express the same idea.
// - Integrity: in Mongo, industry names are copied into every posting, so a renamed industry must be
//   updated in thousands of documents; in PostgreSQL it is one row in core.industries, protected by FKs.
// - Where Mongo fits: free-text descriptions and variable lists (benefits, skills) embed naturally.
// - Every client question here joins postings, companies, pay and industries, so we chose PostgreSQL.
// - Speed was not benchmarked under comparable conditions, so we do not claim one is faster.
